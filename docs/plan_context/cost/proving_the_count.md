# Proving the cost count

Owner decision, 2026-12-24: the counting itself has to be proved.

## Where we are

`#[total]` has AnTT check that a function ends. A `cost` clause says more: that it ends within E steps, and optionally within B bytes of memory traffic and S bytes of space. The compiler's `bounded.rt` works out those numbers, and AnTT checks only that they fit under the clause. So if `bounded.rt` counts too low, a false limit passes. Audits have found that several times:

- Loops that never end were accepted, five ways in one round, and still are unless the function is `#[total]`.
- The published compiler undercounts abstract space for 187 functions of `core`. For example, it charges 32 bytes for `u64::saturating_add` and counts 80 in its body. Because of such charges, both `cost space` limits in `lab/validator/conjunction_77` passed though they are too low: 256 where the compiler counts 288 with revised charges, and 512 where it counts 541. The revision isn't published yet.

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
