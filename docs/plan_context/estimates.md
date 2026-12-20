# ARM and determinism estimates

Track the [build measurements](cadence/results.md) and the
[first MIR milestone](mir/PLAN.md) alongside this initial forecast.
Retain the initial numbers when recording a revision.

## Revision after the first restriction, 2026-12-19

The [typed restriction](mir/results.md) took **45m12s** through the
complete suite. It used an existing compiler interface and a separate
filter. For comparable work on that path, allow **45–100 minutes** with
the compiler ready. Budget 5–15 minutes to check the admitted operations,
10–25 for rules and counterexamples, 5–15 for incremental integration and
25–45 for acceptance. Add [bootstrap time](cadence/results.md) only for
changes to the compiler itself or a cold build. A [generic identity
trial](mir/results.md#possible-next-experiment) would test the next
assumption. This result gives no direct calibration for formal soundness,
concurrency or ARM work. Keep those provisional ranges until measured.

## Initial one-agent forecast, 2026-12-19

**Budget 12–36 elapsed hours for a first compiler restriction.** That
includes 4–12 hours of agent work. For another simple result proof with
an exact contract and a matching library lemma, budget **20–45 minutes**
including verification. The [timed glyph proof](#timed-glyph-proof)
took 24m23s. Only that row has a directly comparable completed task.

Assume one continuously available agent with this checkout, the existing
tools and access to the required hardware. **Work** covers design, edits,
review, short development trials and interpreting failures. **Wait**
covers longer builds, verification and hardware runs. **Elapsed** adds
both with no credit for overlapping work. Each row starts from the same
baseline and includes the acceptance checks in the original estimates
below. Do not sum rows. Hardware procurement, queues, human sign-off and
production support are outside these ranges.

### Determinism with one agent

| Outcome | Work | Wait | Elapsed |
| --- | ---: | ---: | ---: |
| Simple pure result, exact contract already proved | 2–15 min | 18–30 min | 20–45 min |
| Comparable pure pilot from scratch, including specification | 1–6 h | 1–3 h | 2–9 h |
| Reject unknown effects in a small MIR subset | 4–12 h | 8–24 h | 12–36 h |
| Usable opt-in restriction for larger crates | 24–96 h | 16–72 h | 40–168 h |
| Prove the small restriction sound at MIR | 80–400 h | 40–200 h | 120–600 h |
| Prove one synchronized two-worker reduction | 24–120 h | 8–48 h | 32–168 h |
| Reusable restricted concurrent trace and outcome theorem | 300–1,500+ h | 100–900+ h | 400–2,400+ h |

The first restriction gets 1–2 hours to inventory effects, 1–4 to
resolve direct calls transitively, 1–3 to integrate diagnostics and
1–3 to exercise positive and negative cases and review. Allow one to
three full compiler builds with checks. A separate syntax filter would
not satisfy this milestone. Measure the first rejected indirect effect
and the first clean build before widening the subset. Soundness adds
proofs about every admitted instruction and how calls compose. Concurrency
also requires a memory model, an observation policy and progress arguments.

### ARM with one agent

The [dual-platform ARM plan](arm-targets.md) adds macOS and the first
combined native checker forecast. The numbers below preserve the initial
Linux scenario.

Assume AArch64 Linux. The workstation option needs a ready x86 builder.
Native testing needs access to an ARM host. Neither has been timed here.

| Outcome | Work | Wait | Elapsed |
| --- | ---: | ---: | ---: |
| Use an existing x86 builder from ARM, still emitting x86 | 1–4 h | 0.5–2 h | 1.5–6 h |
| Run standalone AnTT natively on ARM | 3–12 h | 1–4 h | 4–16 h |
| First unverified scalar AArch64 executable from MIR | 24–80 h | 16–64 h | 40–144 h |
| Native self-hosting, no machine proof | 200–800 h | 100–400 h | 300–1,200 h |
| Verified scalar subset | 400–1,600 h | 200–800 h | 600–2,400 h |
| Verified parity including threads and optimization | 2,000–10,000+ h | 1,000–5,000+ h | 3,000–15,000+ h |

For first scalar code, allow 2–6 work hours to trace a constant return
and inspect reusable semantics, 8–28 for integer operations and branches,
8–28 for calls, stack, ABI and ELF startup, and 6–18 for unsupported
cases and hardware comparisons. Allow roughly two to eight compiler
builds with checks. Re-estimate after the first native exit and again
after a call crosses the ABI. A verified scalar backend and native
self-hosting have different acceptance tests. Either can come first.

### How the longer estimates break down

These are possible paths, in agent work hours. The wait ranges in the
tables above apply separately. Use the planning scenarios below to
choose a first experiment. They are provisional until the preceding
step has an accepted result. The [determinism milestones](../../PLAN.md#determinism-milestones) break out
the small restriction and the longer determinism scenarios.

| Experiment | Work allocation in hours | Re-estimate when |
| --- | --- | --- |
| Another pure pilot, 4 h | 1 for observation and examples, 1 for the contract, 1 for the lemma and caller, 1 for counterexamples and review | First checked contract |
| Existing x86 builder from ARM, 3 h | 1 for access and feature checks, 1 to select the builder, 1 to reproduce the pilot | First successful remote build |
| Native AnTT, 8 h | 2 for host and toolchain, 2 for allocator and platform calls, 2 for proof and failure controls, 2 for independent reruns and review | First native proof |
| First scalar executable, 50 h | 4 for one exit, 8 for integers, 8 for branches, 6 for stack layout, 6 for the call ABI, 6 for ELF startup, 6 for refusals, 6 for hardware comparisons | Exit, then first cross-function result |
| Native self-hosting, 500 h | 60 for host runtime, 100 for remaining operations, 100 for linking and ABI coverage, 80 for compiler bring-up, 100 for convergence, 60 for regression checks | First native compiler crate |
| Verified scalar subset, 1,000 h | 180 for machine and Linux semantics, 120 for the process theorem, 180 for instruction lemmas, 200 for calls and memory, 160 for layout and loading, 160 for end-to-end composition and controls | First proved return from a loaded executable |
| Verified parity, 6,000 h scenario | 1,000 for scalar verification, 1,200 for broader instruction coverage, 1,200 for concurrency, 1,000 for optimizations, 800 for runtime and linking, 800 for composition and independent validation | First verified scalar subset and first weak-memory example |

Split a research allocation into short trials before committing to it.
Record start, finish, tool waits, observed outcome and the next estimate.
An unsupported premise can end a line of work. Avoid treating these
allocations as a queue of tasks.

### How to interpret the ranges

* The [two full local runs](../results.md) took 18m33s and 22m31s
  with tools already built. The agent reached the first development
  proof in 77 seconds. That interval includes a cached proof check.
  The 2–15 minute work allowance leaves room for a few revisions.
* In the original forecast every stage included the compiler.
  The [five stage times](../results.md#compiler-bootstrap)
  summed to 6h11m and 6h33m on x86. With AnTT, local tests and overhead,
  allow about 8 hours for a full rebuild and check here. This assumes
  quick experiments can use the built tools between full builds.
  ARM build times and the compiler's own full proof suite are unmeasured.
  The [rebuild experiments](rebuilds.md) measured faster development
  paths. Only stage 1 was timed with a previous compiler as the seed.
* The two short implementation budgets above are engineering estimates.
  The longer research ranges are rough scenarios with very low confidence.
  They assume usable semantics and that the required lemmas can be proved.
  Missing semantics or a failed proof strategy could exceed even the
  upper end. Revisit after a checked scalar lowering or the first
  preservation lemma. No universal human-to-agent conversion is assumed.

## Original human effort estimates

Planning estimates for the initial release, 2026-12-18. Each range is
**cumulative effort for the stated outcome**. Do not add rows. One
person-week means five focused engineering days by someone familiar with
compilers and proof assistants. Include implementation, review, negative
controls and a reproducible demonstration. Exclude unattended compute,
learning the toolchain, upstream changes and production support. The
long ranges have low confidence. They are engineering judgments, not
measurements of agent throughput or commitments to implement these options.

### ARM

Assume little-endian AArch64 Linux, native hardware available for testing,
and the current Linux x86-64 host for cross-development. macOS, iOS,
32-bit ARM, an ARM machine interpreter service and Windows are separate.

| Outcome | Difficulty and effort | Acceptance and main cost |
| --- | --- | --- |
| Standalone AnTT on ARM | Moderate, 1–3 person-weeks | Pin host tools and audit platform calls, allocation, page sizes and native extensions. Run positive and negative proofs twice with independent caches on ARM. |
| Run the existing compiler from an ARM workstation via an x86 Linux VM or remote builder | Moderate, 1–2 person-weeks | Require the existing CPU features in the guest or builder and reproduce one verified x86 example. This still generates x86 code. |
| First unverified AArch64 executable from MIR | Hard, 8–16 person-weeks | One baseline path for integers, branches, calls, stack and Linux exit. Test ELF and calling convention on hardware against an independent MIR result. Reject unsupported features. |
| Native self-hosting with broad language support, without a machine proof | Very hard, 9–18 person-months | Cover compiler-used operations, ABI, relocations, runtime, allocator, assembly, atomics, AnTT image and bootstrap. Require a clean fixed point and differential tests. No O3 parity assumed. |
| Verified scalar subset | Research, 12–30 person-months | State an ARM process theorem and discharge one baseline lowering path through executable bytes, with explicit unsupported operations. Assumes usable instruction and Linux semantics can be adapted. |
| Verified parity including threads and optimization | Research, 4–10+ person-years | Extend machine and OS models, prove weak-memory and atomic refinements, cover runtime, SIMD, code generation, fallback and bootstrap, and validate against hardware. Missing reusable semantics could dominate this range. |

[The bootstrap](../../rattle/bootstrap/steps.sh) targets x86-64 musl
and executes the compiler it just produced. An ARM Rust toolchain alone
cannot make the self-hosted stages run natively. The [three generators](../../rattle/compiler/backend/README.md)
share an ABI and a theorem tied to [x86 and Linux](../../rattle/compiler/backend/refinement/README.md).
At the pinned release, excluding symlinks, codegen has 8,169 Rattle or
AnTT files and refinement has 608. These counts show the review surface.
Many definitions can be shared and file counts do not predict effort.

**First decision point.** Spend 3–5 person-days of the relevant range
tracing one constant-returning function through startup, the ABI, ELF
emission and the theorem statement. Check which ARM semantics can be
used in AnTT before committing to the verified path. If the goal is
editing and checking proofs on ARM, start with the checker alone.

### Determinism

Freeze the executable, inputs, environment response function and initial
logical state. Vary all admitted choices. Compare the complete returned
value and final visible state first. Add ordered effects, failure and
progress only when explicitly included. See the [execution report](../determinism.html)
for the assumptions and counterexamples.

| Outcome | Difficulty and effort | Acceptance and main cost |
| --- | --- | --- |
| Prove one pure kernel has a unique normal result | Low to moderate, 2–5 person-days with an exact contract, 1–3 person-weeks for the pilot from scratch | Check two results against the same function, test a real caller and refute a changed result. Progress and resource aborts remain separate. |
| Reject nondeterminism in a small MIR subset | Moderate, 2–4 person-weeks | Single-threaded integers, immutable data and direct calls only. Reject unfamiliar operations, recursion, mutable state, addresses, floats, clocks, randomness, I/O, FFI, assembly and concurrency. Require total contracts and fixed arithmetic. Include transitive failure diagnostics and integration tests. |
| Usable opt-in restriction for larger crates | Hard, 2–4 person-months | Add local mutation with alias checks, generic specialization, trait and drop resolution, dependency summaries, invalidation and post-lowering checks. Reject unresolved targets. Test with the codec and multiple libraries. |
| Prove soundness of the small restriction at MIR | Research, 3–6 person-months | Formalize the admitted syntax, relate two machine states, prove preservation and agreement on return for every admitted program. Separately justify progress under fixed resources. A compiler pass alone supplies no such proof. |
| Prove one real concurrent example independent of schedule | Hard, 1–3 person-months | Two workers with a synchronized reduction and join. Establish linearization, visibility, arithmetic bounds, fairness and termination. Refute last-writer agreement. The two-order mathematical example only assumes indivisible updates. |
| Reusable concurrent trace and outcome theorem | Research, 9–24+ person-months | A restricted class of protocols with deterministic environment replies. Cover observable prefixes, divergence, equivalent states, weak memory, scheduler fairness and resource failures. Recheck that the backend transports the exact observation. |

A blanket theorem for the language as it stands is false. A last-writer
program has two legal answers even with fixed arguments. A sound restriction
can reject some deterministic programs. A relational proof can admit a
program with internal choices when they cannot change the observation.
Identical output can coexist with different traces. Fixing the scheduler
or seed proves neither property for all schedules.

**Recommended first increment.** Budget 2–4 person-weeks for the strict
subset. Allocate 2–4 days to the effect inventory, 3–6 to transitive
resolution, 2–4 to integration and diagnostics, and 3–6 to controls and
review. Start at [Statement](../../rattle/compiler/mir/src/body.rt)
and [Rvalue](../../rattle/compiler/mir/src/rvalue.rt). Fail closed on
unknown calls and revalidate after specialization. Require independent
known answers for pure code and a counterexample hidden in a helper.
Measure false rejections before widening the policy. Use a two-run proof
as a separate option for selected kernels. Keep general MIR and machine
semantics unchanged.

Neither estimate promises hardware-level equality for every run.
[Behavior](../../rattle/compiler/backend/refinement/behavior/src/Behavior.antt)
and the [backend theorem](../../rattle/compiler/backend/refinement/README.md)
already describe fair runs and observations, but allow resource aborts,
exclude foreign code and distinguish system calls from external effects.
A stronger machine-level guarantee needs a new scope estimate after the
MIR proof and resource model are established.

## Timed glyph proof

The original estimate was **2–5 person-days** for a pure function with
an exact contract. The [experiment](../results.md#deterministic-return-value-of-glyph)
started from `bc053b859` with a built compiler, a working development
cache, the verified `glyph` implementation and a test harness. The new
work was to prove that two normal returns agree, add a caller, and
make the verifier reject a change to just one call.

All times are local on 2026-12-19 (EST, UTC−05:00). The start and
finish use the same host clock. The finish is the successful exit of
the full local suite, before recording the result and publishing it.

| Milestone | Time | Elapsed from start |
| --- | --- | ---: |
| Start | 10:59:52 | 0 |
| Development proof accepted | 11:01:09 | 1m17s |
| Changed-input counterexample confirmed | 11:01:27 | 1m35s |
| Full `./test` started | 11:01:43 | 1m51s |
| Full suite passed, including verdict and both negative controls | 11:24:15 | **24m23s** |

The suite itself took 22m31.408s, about 92% of total elapsed time.
This includes a fresh Bazel proof build, the executable run, the
changed-input and corrupted-table builds, and unrelated regression
checks. The development trial reused a cache and gave no program verdict.

For planning a similar agent task on this host, use **about 25 minutes**
as a first observation with the tools already built. The original
2–5 person-days substantially overestimated elapsed time for this case.
It was a human effort estimate, and this run measured no human control
group. The exact specification and a library lemma made the proof short.
One run gives no general speed multiplier for new specifications, MIR
soundness, concurrent programs or ARM support.
