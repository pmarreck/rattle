# Bounding work in the interpreter

How much work is left when a function makes a call? Some of the
budget has to pay for the function it calls. The rest must pay for
what the caller will do with the answer. Spending the entire budget
on each part would count the same allowance twice.

This experiment checks a proposed price against the semantics of the
program. From the repository root, with this project's AnTT on PATH,
run `bash lab/cost/check`. It checks both libraries and tries changes
that have to be refused in specific proofs. One drops the cost of the
waiting caller. Another leaves out the cost of a reservation.

## What to read

Start with [Result.antt](src/Result.antt). Given the proof for a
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

[Prices](src/Prices.antt) assigns a price to each supported event.
An unknown price is a refusal. [Plan](src/Plan.antt) builds proofs
for a subset of straight-line code, branches, labeled blocks and
direct calls. [Bundle](src/Bundle.antt) puts each helper in a table
with its identity and its proof. Every call needs a lower [rank](src/NoCycle.antt), so
a circular table cannot justify itself. This rule doesn't handle loops,
recursion, general memory access or system calls.

[Log](src/Log.antt) tracks what has been spent and what remains for
the active call and the waiting callers. [Run](src/Run.antt) applies it
to the original machine steps. [Fuel](src/Fuel.antt) and
[Clock](src/Clock.antt) account for the moves. [Before](src/Before.antt)
and [Finish](src/Finish.antt) work directly with the interpreter's
unlabeled threads.

You still have to judge the choice of events and prices. A move can
include many operations. Neither count is a bound on CPU instructions
or time. The compiler does not require this proof for a cost clause.
