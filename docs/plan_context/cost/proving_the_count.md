# Proving the cost count

Owner decision, 2026-12-24: the counting itself has to be proved.

## Where we are

`#[total]` has AnTT check that a function ends, on every input that meets its `requires`. A `cost` clause says more: that it ends within E steps, and optionally within B bytes of memory traffic and S bytes of space. The compiler's `bounded.rt` works out those numbers, and AnTT checks only that they fit under the clause. So if `bounded.rt` counts too low, a false limit passes. Audits have found that several times:

- Loops that never end were accepted, five ways in one round. Now a function with a `cost` clause that loops or calls itself has to be `#[total]`, so a mistake in the loop rules can't admit one that is endless on an input that meets its `requires`.
- The compiler had a fixed charge for each of the small functions of `core` that it knows. For 187 of them the charge was lower than what the compiler itself computes from the body: all 187 in abstract space, and 26 of them also in steps. For `checked_index_mut` the compiler charged 12 steps and counted 100 in the body, and that count still used some of the low charges. The charge is 102 now.

The second mistake let two published limits pass that the corrected compiler refuses, both in `lab/validator/conjunction_77`. `run` promised at most 256 bytes of abstract space, and the compiler now counts 288. `main` promised 512, and it counts 541. The limits of the 64-byte example, the zlib library and the PrintableBinary library still pass with the corrected charges.

The compiler now compares each charge with the body when it checks `core`, and refuses `core` if one is too low. That is still the compiler's own counting. A mistake in its rules would be in both numbers, and the comparison wouldn't show it.

Until this is done, public text says that cost limits are **checked**, and never that they are proved.

## Done means

1. A definition in AnTT of what a run costs, over the semantics that Rattle's proofs use (`RattleDenotation` and `RattleMachine`), and not over a copy of it.
2. A theorem for each function with a `cost` clause: every run from a state that meets its `requires` stays within each limit at every point, including a run that hasn't returned yet.
3. `bounded.rt` only suggests terms. If it suggests a wrong one, AnTT refuses the function.
4. No table of trusted costs. A `core` function's cost comes from its own body or its own proved clause.
5. Negative controls that make `bounded.rt` count too low, one for each rule that it has now, and that AnTT refuses without help from the compiler.
6. The threat model no longer lists `bounded.rt`.

## A possible order

1. Take the `core` table out of the trusted code by giving those functions `cost` clauses, checked like any other.
2. State the cost of a run, and prove the rules for straight-line code, branches and calls. `lab/determinism/rules/src/Cost.antt` has the algebra already.
3. Loops: a ghost counter with the invariant that what is spent, plus what the measure still allows, is within the limit. `#[total]` already supplies the measure.
4. Recursion, in the same way, over its size.
5. Drop the recognizers from the trusted base, and then the word "checked" from the public text.

Steps here are steps of the MIR. Limits on machine instructions and on the real stack frame are a separate commitment.

## What the first experiment covers

We tried the [proof](../../../lab/cost/README.md) on 52 real functions.
The ordinary compiler checks the additional statements when the
experiment asks for them. An author can still leave them out. A required
check must demand the right statement for the right function and its
declared limit. A reader must be able to see which limits still have only
the ordinary checks.

Consider `roundtrip_byte`, which encodes one byte and decodes the result.
It promises at most 1,536 abstract steps. In the experiment, AnTT accepted
a bound of 183 on the price of the events in every finite run starting
with that call, including runs that stop in the middle. It includes the
work of the functions it calls. We don't know whether any input needs
all 183. This tells us nothing about how many CPU instructions run.

We used the compiler's generated bodies for the PrintableBinary source
in `lab/codec/printable_binary`. The proof covered 52 of the 55 functions
that declare a step limit. The other three use slices. Two more functions
opted out. The theorem applies to any interpreter program that has the
specified bodies and types at the stated identifiers, the x86-64 target
and a positive type depth limit. We provide an example table that meets
those conditions. The experiment doesn't establish them for a linked
executable.

The price comes from a log. The proof carries the log through each step
of Rattle's machine semantics. It shows that adding those labels doesn't
change the run. Readers still need to judge which event to record at each
statement and how much to charge for it. At each call, the rest of the
budget has to cover both the function being called and what the caller
does when it returns.

A separate proof limits how often the interpreter moves this call
forward. Each call takes at most four moves of its own to enter, reserve
space for a frame and tables, and return. For a bound of 183 that gives
at most 736 moves, including the initial call. At each point before the
thread returns or faults, it can make another move. If it gets to keep
moving, it must reach a return or a fault within the bound. The machine
can also pause, wake sleepers or stop early for lack of resources.
This proof alone doesn't guarantee a successful return.

The proof rules out explicit memory requests in the 52 functions and
their callees before the interpreter starts cleanup after return.
Reservations are allowed. This leaves out memory used by the interpreter,
the actual stack and the instructions the compiler emits. The proof
doesn't cover the command-line program or zlib.
