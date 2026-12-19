# ARM and determinism estimates

Planning estimates for the initial release, 2026-12-18. Each range is
**cumulative effort for the stated outcome**. Do not add rows. One
person-week means five focused engineering days by someone familiar with
compilers and proof assistants. Include implementation, review, negative
controls and a reproducible demonstration. Exclude unattended compute,
learning the toolchain, upstream changes and production support. The
long ranges have low confidence. They are engineering judgments, not
measurements of agent throughput or commitments to implement these options.

## ARM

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

## Determinism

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
