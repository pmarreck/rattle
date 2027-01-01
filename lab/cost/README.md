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
