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
