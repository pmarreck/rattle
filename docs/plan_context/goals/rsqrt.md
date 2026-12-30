# A correctly rounded reciprocal square root in Rattle

On 2026-12-29 the owner put this goal immediately after the
[bounded release](production.md) and before the codecs. These are acceptance
criteria. Keep R01 open until an independent AI reviewer can reproduce the
required results and agrees with the claims.

## What answer should the function return?

Specify the answer independently of both implementations. For positive
finite binary64 input `x`, the mathematical answer is the positive `y`
with `x y² = 1`. For a positive candidate `z`, comparing `x z²` with 1
using exact integers tells us which side of the answer it lies on.
This works for a midpoint too. Prove that the selected neighbors really
are adjacent, including across exponent boundaries.

Cover all input bit patterns in each of the four modes, including subnormals,
both zeros, infinities and quiet and signaling NaNs. Specify sign, payload,
quieting and returned flags. Distinguish the API's status from hardware
exception flags. State the required floating-point environment. Preserve
CORE-MATH's MIT license and author credits for adapted code.

## Evidence required to ship

1. Prove correct rounding and special cases for the actual Rattle function.
   Connect the integer specification to the operations, including any
   rounding of intermediate results and any fused operations. Prove when
   refinement can be skipped. For the refinement loop in `core_math_rs`
   at `586bf388cce9`, two iterations is a conjecture for positive finite
   inputs reaching it with a correctly rounded final sum. Derive the bound
   for whichever implementation ships.
2. Pin the upstream C and Rust oracles and their build settings. Report
   bit-for-bit differential tests on a published corpus separately from
   proofs. Include raw bit patterns, boundary cases and hard rounding cases.
   For universal equivalence, prove equality with each oracle directly or
   prove that each meets the same fully specified output contract. Without
   that proof, agreement beyond tested cases is conditional on the oracle's
   correctness. Leave universal equivalence open. If the oracles disagree,
   preserve the reproducer and bring the conflict to the owner. Never
   discard an input or silently normalize NaNs.
3. Prove termination and safety, including intentional wrapping, shifts and
   conversions. Prove steps, zero heap allocation, retained memory, stack
   and native instruction limits for the code and call boundary claimed.
   Record the assumptions and identify the exact binaries. Qualify missing
   target support before claiming a native bound on that architecture.
4. Start with Linux amd64. Before measuring on arm64, implement and qualify
   the floating-point operations, calling convention, translation and
   native resource proofs needed by this function on that target. Do this
   within R01, independently of the later codec work in N02 through N05.
   For each target, fully optimize all three builds for the same instruction
   set, enable hardware fused multiply-add and verify the generated code.
   Match call boundaries, inlining policy and rounding-mode setup. Time
   result-only calls separately from calls that also deliver status.
   Account for the C floating-point environment and Rust's explicit status
   API. Fix the workloads and decision rule before timing. Measure ordinary
   inputs and hard cases separately. Require a reproducible CPU time win over
   both on each architecture. Show regressions and uncertainty. Report
   retired instructions, cycles and elapsed time separately.
5. Give the independent reviewer a clean-checkout replay of the proof, oracle comparisons,
   bounds and benchmarks. Have the reviewer try wrong last bits, an unsafe
   refinement decision and an understated bound. Record the verdict and
   resolve any objections before publication.

## Browser demonstration if feasible

Let an outside expert enter a binary64 bit pattern and rounding mode, run the
function and inspect the answer, flags and exact rounding comparison. Identify
what ran locally and which evidence comes from native builds. Offer the
independent replay and a deliberately wrong answer that the check rejects.
Ask before a large download. Verify the public link from a fresh browser.
The owner handles outreach to the CORE-MATH authors and shares the link.
