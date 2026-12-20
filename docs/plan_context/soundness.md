# What the determinism proof must establish

**First prove a claim about the actual MIR accepted by the restricted
compiler.** The [current filter](../../lab/determinism/mir/restrict.rt)
runs before baseline code generation. Its [ten controls](mir/results.md)
are examples. A universal claim needs a machine-checked argument for every
accepted input. The [glyph result](../results.md#deterministic-return-value-of-glyph)
proves one normal-return property and provides a small comparison case.

## First theorem and completion criteria

Fix the same well-typed program, entry, target, limits and equal observable
inputs. For the first subset, `main() -> u8` takes no arguments and the
application makes no external calls. Compare helper calls with equal
arguments. Quantify over all executions permitted by
[Rattle's MIR semantics](../../rattle/logic/semantics/README.md), including
choices the tests never exercise. State the assumptions about initialization
and the trusted frontend explicitly.

1. **Specify the [domain](domain/PLAN.md).** Define admission independently
   of the code under test. Show a real byte program is in it. Distinguish
   unused pointer slots from accessed ones. Include the entry ID, reachable
   units and resolved calls, even behind untaken branches.
2. **Prove the [rules](rules/PLAN.md).** Equal observable state must give
   matching observations and related successors under every admitted
   operation. Prove that unobserved data cannot affect a later observation.
   Cover the precise [syntax](../../rattle/logic/semantics/language/src/Syntax.antt)
   and [denotation](../../rattle/logic/semantics/denotation/src/Denotation.antt).
3. **Compose [runs](runs/PLAN.md).** If both runs return normally, prove
   equality of the returned byte. Separately establish safety and progress
   with explicit resource premises. Two runs that always abort satisfy
   the normal-return implication vacuously. Include a returning execution
   and a low-resource case. Where a run may abort, diverge or fault, either
   prove agreement on that outcome or restrict the claim and describe the
   remaining gap.
4. **Prove [checker soundness](admission/PLAN.md).** Show every accepted
   program satisfies the admission predicate, or require independently
   checked evidence for each acceptance. Ensure the theorem refers to the
   exact decoded input the backend receives. A changed entry, function
   body, callee, target or code generation mode must invalidate old evidence.
   Check the combined theorem from a fresh cache and publish all assumptions.

Each stage requires checked AnTT declarations, no unexplained holes or
new axioms, and negative controls that fail for the intended reason.
An admission test may conservatively reject a deterministic program.
That is a coverage issue. Accepting an unproved case breaks the guarantee.

## Extending the guarantee

The long-term goal covers every program admitted for deterministic
execution. Compare ordered observable events and outcomes for equal
external replies. For infinite behavior compare every finite prefix and
distinguish continued progress from deadlock. State fairness assumptions
and any restrictions on the environment. Timing, object bytes and the
side effects of an external system require their own observation models.

- [Executable correspondence](transport/PLAN.md) needs an exact link to
  the [verified backend theorem](../../rattle/compiler/backend/refinement/README.md).
  Address the gap between verified MIR and the current unproved filter.
  The theorem allows immediate stack overflow and process termination by
  an external signal. A proof conditional on sufficient resources must
  say how the executable satisfies those premises. Qualify each target
  and optimization mode independently.
- [Larger crates](crates/PLAN.md) introduce specialized functions,
  traits, drops, memory and aliases. Reopen the affected proofs with each
  extension. A new instruction remains excluded until the proof covers it.
- [Two workers](reduction/PLAN.md) provide a first schedule-independent
  reduction. Use a last-writer counterexample before attempting a
  [reusable trace theorem](traces/PLAN.md). Preserve weak-memory behaviors
  in the [machine model](../../rattle/logic/semantics/machine/src/Machine.antt).
  A fixed test schedule covers one execution.
- For each release, enumerate every path that can emit a deterministic
  artifact. Require a proof for its observation, runtime, target and
  assumptions, or close that path. Publish the coverage and counterexamples
  before making a 100% claim.

## Estimates and revision log

The [initial scenario](estimates.md#determinism-with-one-agent) for the
first four milestones allocates 40 + 80 + 80 + 40 = **240 agent work
hours**, within the original 80–400 hour range, plus 40–200 hours of
checks and build waits. These are research estimates. The 45m12s filter
implementation reused compiler interfaces. It did not measure proof work.

Start with the two-hour mapping exercise. Re-estimate after the first
checked expression, the first direct-call lemma and the first link between
a real checker decision and a proof. Preserve each original estimate.
Record start and finish with time zone, elapsed time, overlapping tool
waits, proof or counterexample, commit, and revised estimate for the
next comparable step. Parent estimates summarize children. The generic
identity pilot is included in the larger-crate estimate.

On December 20 the [first MIR proofs](domain/results.md) took 12m06s
through initial checks. Keep the original 240-hour scenario for comparison.
The five hours budgeted for the first two steps are now measured. The next
two syntax tasks have a revised allowance of 1.5–3.5 hours combined, leaving
about 32–34 hours of the original domain scenario including 30 hours for
typing, resolution, equivalence, outcomes and nonvacuity. Revisit those
items as evidence arrives. The [SIMD experiment](simd/results.md) tests
one operation outside the scalar admission boundary.
