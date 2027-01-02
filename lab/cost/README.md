# Bounding work in the interpreter

How much work is left when a function makes a call? Some of the
budget has to pay for the function it calls. The rest must pay for
what the caller will do with the answer. Spending the entire budget
on each part would count the same allowance twice.

This experiment checks a proposed price against the semantics of the
program. From the repository root, with this project's AnTT on PATH,
run `bash lab/cost/check`. It checks the compiler’s statements and tries changes
that have to be refused in specific proofs. One drops the cost of the
waiting caller. Another leaves out the cost of a reservation.
We test the definitions too, because a proof can still pass if the log
stops recording each trip back to the top of a loop.

## Computing bounds from function bodies

The [metered experiment](metered/prepare) checks a proof library for
computing limits on interpreter steps and memory traffic from compiled
function bodies. It runs separately from the released `#![bounded]`
checker. A traffic limit counts bytes moved by loads and stores. It
doesn't tell you how much memory is live at once.

The experiment rechecks shared proofs with a different price table.
For instance, a load from a struct field pays for the field it reads.
[Location](metered/src/Budget/Location.antt) follows the projection
through the type declarations. If the analysis can't resolve the place,
it declines to give a price. The test swaps the variant and field indices
and checks that the proof fails.

A loop needs more than a price for its body. Each trip back to the
top must reduce the work left. [Progress](metered/src/Budget/Progress.antt)
checks that property. [Turns](metered/src/Budget/Turns.antt) charges
for the prefix, the loop and the code that follows. With a recognized
[guard](metered/src/Budget/Guard.antt), an exhausted counter leaves just
three steps to pay for at the loop head. The program compares the index
with the limit, takes the branch and exits. Those steps move no bytes.
If the checker cannot establish that exit, it reserves a full turn.

A countdown can start at a literal and subtract one on each trip back.
The checker tries the locals in declaration order. It accepts a counter
only if every path back makes the same strict subtraction and leaves
the result intact. A path that exits the loop need not subtract. If
the subtraction faults at zero, execution cannot take that back edge.
Wrapping subtraction can turn zero into a large value, so it fails the
check. The [examples](metered/controls/Countdown.antt) also cover an
early continue and a call that overwrites the counter.

Run `bash lab/cost/metered/check` with the project's AnTT on PATH.
On x86-64 Linux, `./test` includes it. The check assembles the proof
library in a fresh directory. The [linker patch](metered/linking/locals.patch)
lets the proof inspect local calls at their declared ranks while keeping
those functions out of the exports available to other crates.

The [fixture](metered/fixture/rows.tsv) supplies candidates for testing
the interface. Each row lists a slot number, function ID, type arguments,
steps, bytes and the kind of evidence to request. An `export` needs a
position in the table. A `fixed` plan can use that position for a
local or exported call. For `linear` and `derived` plans the two prices are intercepts.
The next four fields identify the counter and limit locals and give
the two slopes. A derived plan also names a helper's slot and supplies
a proposed expression and a test for its meaning.

Every row ends with the proposed peak in bytes of explicit stack
storage. A caller that keeps five bytes live while a callee uses eight
needs thirteen bytes. If the first scope ends before the second starts,
eight suffice. [PayloadPeak](metered/src/Budget/PayloadPeak.antt)
counts the live payload on one thread, including failed attempts to
reserve storage. The peak holds for every argument, while the step and
traffic limits require a call within its contract and no sleeping threads
at entry. The count excludes padding, native call frames and the heap.
[ScopeKeys](metered/controls/ScopeKeys.antt) checks that different type
arguments can select different prices for the same function.

Slot numbers identify entries across changes to the order of the fixture.
The fixed table lists callers before the functions they use. The checker
can then price a caller from the checked tail of the table. A separate
list holds varying plans. Both lists require a matching storage proposal.
The [storage patch](metered/linking/storage.patch) lets the event proof
handle explicit stack allocation in the assembled library. The proof
of the peak is a separate obligation on the same trace.

[The generator](metered/fixture/render.awk) writes the table and its
position proofs. The check compares both files with saved hashes, then
AnTT checks the proofs. This checks how an entry is selected. To prove
the candidate prices, a client must also supply the linked program
and show that the calculations on its bodies agree with the candidates.

[Receipt](metered/src/Budget/Receipt.antt) lets clients share that proof
for a nonempty table. It ties the entries to one linked program. In a
private build we checked two programs with the same compiler and proof
library, changing the request table for each program.

The experimental link is private. The released compiler does not derive
these bounds for arbitrary programs. This experiment gives no bound
on heap use or native stack frames. A proof about the fallback body
of an assembly function gives no price for its machine instructions.

## What to read

Start with [Result.antt](../../rattle/logic/statements/src/Budget/Result.antt). Given the proof for a
particular function and a number n, it gives you all of the following.

* **Events.** Invoke the function on its own with no generic arguments.
  Choose any list of argument values, result type and initial world.
  In every finite run the [log](labels/README.md) has a defined price
  of at most n. So does every prefix of that log. This includes runs
  that fault, run out of resources or haven't returned yet.
* **Thread moves.** The interpreter can make at most 4 × (1 + n)
  moves of this thread. Each call can enter, reserve a frame, reserve
  tables and return. The initial call needs its own allowance because
  it has no calling statement. The interpreter can pause indefinitely,
  even after it has halted. Pauses, wakeups and cleanup after the last
  return are outside the move count.
* **Memory.** Until cleanup the thread can make internal moves, halt
  or run out of resources. No requests to read or write memory occur.
  Reservations are allowed. This says nothing about the size of the
  stack, the memory used by the interpreter or what cleanup frees.
* **Progress.** At every point the thread has either returned or
  faulted, or it can make a move. Every such move leads to the same
  guarantee with one fewer move left. If it keeps getting to move, it
  must return or fault. The machine can also abort at a reservation.
  Ruling out faults and proving there is enough room are separate jobs.

## How it works

[Prices](../../rattle/logic/statements/src/Budget/Prices.antt) assigns a price to each supported event.
An unknown price is a refusal. [Plan](../../rattle/logic/statements/src/Budget/Plan.antt) builds proofs
for a subset of straight-line code, branches, labeled blocks and
direct calls. [Bundle](../../rattle/logic/statements/src/Budget/Bundle.antt) puts each helper in a table
with its identity and its proof. Every call needs a lower [rank](../../rattle/logic/statements/src/Budget/NoCycle.antt), so
a circular table cannot justify itself. This rule doesn't handle loops,
recursion, general memory access or system calls.

[Log](../../rattle/logic/statements/src/Budget/Log.antt) tracks what has been spent and what remains for
the active call and the waiting callers. [Run](../../rattle/logic/statements/src/Budget/Run.antt) applies it
to the original machine steps. [Fuel](../../rattle/logic/statements/src/Budget/Fuel.antt) and
[Clock](../../rattle/logic/statements/src/Budget/Clock.antt) account for the moves. [Before](../../rattle/logic/statements/src/Budget/Before.antt)
and [Finish](../../rattle/logic/statements/src/Budget/Finish.antt) work directly with the interpreter's
unlabeled threads.

You still have to judge the choice of events and prices. A move can
include many operations. Neither count is a bound on CPU instructions
or time. The [compiler's additional check](../../docs/plan_context/cost/proving_the_count.md#how-the-compiler-asks-for-a-proof)
applies to part of the language. A cost clause can still pass the
ordinary check without an event proof.
