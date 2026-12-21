# PLAN

The fork maintainer owns these experiments in priority order. See [intent](INTENT.md) and the [qualification record for e08e7b451](docs/results.md).
For native determinism work, start with the [research handoff](docs/plan_context/native/RESUME.md).

## Rebuild isolation


## Determinism milestones

- [x] Implemented the opt-in [MIR restriction](docs/plan_context/mir/PLAN.md) for the restricted direct-call subset. [Measured 45m12s](docs/plan_context/mir/results.md) including full acceptance. (impact: 10, exposure: 10, upfront: 7, carrying: 4, id: 01a28fa6695273508800e9fdf7f35d2f, done: 2026-12-19T23:28:59.703989099-05:00)
- [x] Define [admitted MIR and equivalent inputs](docs/plan_context/domain/PLAN.md). State exactly which outcomes count as equal, including the assumptions on resources and the environment. (ETC: 40, impact: 10, exposure: 5, upfront: 8, carrying: 4, id: 01a28fad750f7493865be797a104cb86, done: 2026-12-20T10:52:12.809252663-05:00)
- Prove [preservation for each admitted rule](docs/plan_context/rules/PLAN.md) in AnTT, including both branches and transitively resolved calls. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75447730bad921eaf1e732c5)
- Lift the rule proofs to [whole MIR executions](docs/plan_context/runs/PLAN.md). Prove agreement on normal returns, then establish progress and account for faults and resource aborts. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75797a55abd513aabd1ddaa6)
- Establish [formal soundness of the implemented restriction](docs/plan_context/admission/PLAN.md). Connect acceptance of the exact MIR to the proved domain and check the composed theorem independently. (ETC: 40, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75ae7a78a79949e40bead0e4)
- Scope [executable determinism](docs/plan_context/transport/PLAN.md) for the verified baseline. Identify gaps in runtime, resource and target assumptions before estimating the machine proof. (ETC: 12, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2937c0c51732c9f94fcca0f551da9)
- Extend the restriction to [larger crates](docs/plan_context/crates/PLAN.md) one proved feature at a time. Budget engineering separately from renewed proofs. (ETC: 60, impact: 5, exposure: 5, upfront: 7, carrying: 5, id: 01a2937c0d637a1fbf9fe8b9743339e1)
- Prove one [two-worker reduction](docs/plan_context/reduction/PLAN.md) independent of scheduling under explicit synchronization and progress assumptions. (ETC: 72, impact: 5, exposure: 5, upfront: 8, carrying: 4, id: 01a2937c0e487cf0a517abf2b351c561)
- Generalize to [concurrent traces and outcomes](docs/plan_context/traces/PLAN.md) under weak memory and fixed environment replies, including aborts and divergence. (ETC: 900, impact: 5, exposure: 5, upfront: 10, carrying: 7, id: 01a2937c0f29742d8d4fb97cbe0ab346)
- Require [end-to-end evidence](docs/plan_context/soundness.md#extending-the-guarantee) for every supported deterministic compilation path. Keep unproved paths closed. Estimate coverage after the first verified executable. (impact: 10, exposure: 10, upfront: 10, carrying: 6, id: 01a2937c103571f1b34e467f48493d3e)
- [x] Prove [the nested scalar program](docs/plan_context/runs/results.md) under a metered stack policy and check the linked amd64 and [ARM64 routines](docs/plan_context/arm64/stack.md) at the boundary. (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a295b184f772f88996cd16d8f2ba2c, done: 2026-12-20T19:15:09.418203290-05:00)
- [x] Connect the [serialized MIR proof](docs/plan_context/transport/results.md) to decoded amd64 and [ARM64](docs/plan_context/arm64/bridge.md) routines for every paired stack budget. (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a297456e49773595cbd191cc52e07f, done: 2026-12-21T01:24:10.583989092-05:00)
- [x] Research [deterministic native execution](docs/plan_context/native/RESUME.md) and test whether a fresh reader can reconstruct the next Rattle proof from the compressed paper. Allow 10–20 min for research, 10–25 min to write, 5–15 min for review and corrections. (ETC: 1, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a29922cfdf757ba0815eb09b962c1d, done: 2026-12-21T10:56:22.468485913-05:00)
- [x] Finish accepting the [live-byte MIR proof](docs/plan_context/native/storage.md). Two native ARM suites passed. Collect the amd64 Verdict results, record timings, verify the refusal controls and commit the isolated proof and measurement notes. (impact: 10, exposure: 5, upfront: 5, carrying: 2, id: 01a29937a269704ebe984e6049e61170, done: 2026-12-21T15:55:56.263102885-05:00)
- [x] Integrate the in-progress [amd64 live-byte model and probes](docs/plan_context/native/probes.md). Preserve the detached prototype, bind both linked images to the proof, isolate the Nix checks, verify all controls and report funded equivalence and the missing logical shortfall. Track [estimates and actuals](docs/plan_context/native/storage.md#next-proof-boundary). (impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a29a45efd87b069f45b499ff5c5d2f, done: 2026-12-21T16:31:20.918745767-05:00)
- Prove an actual logical precheck with exact early-failure prefixes (Q=0 at cursor 0, Q=1 at cursor 1) for both baseline and folded amd64 live-byte images while preserving the unchecked counterexamples, then extend to a caller-visible output buffer, both ARM64 ABIs and SIMD. (context: docs/plan_context/native/storage.md, impact: 10, exposure: 5, upfront: 7, carrying: 3, id: 01a29a842401735cbc573b682d53ca98)

## ARM compatibility

- [x] Qualify [native AnTT on macOS and Linux ARM64](docs/plan_context/arm/PLAN.md) with positive proofs and refusal controls on each system. [42m06s including the x86 regression suite](docs/plan_context/arm/results.md). (ETC: 6, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2937c10fb7e6ca41dd23811cab133, done: 2026-12-20T08:23:50.212489216-05:00)
- After both checker runs, scope Linux ELF and macOS Mach-O targets separately. Test scalar returns and cross-function calls on each before self-hosting and machine proofs. (context: docs/plan_context/arm-targets.md, impact: 5, exposure: 5, upfront: 9, carrying: 6, id: 01a2937c124477f29e4570ceb8de66e5)

## SIMD

- [x] Qualify [packed byte XOR](docs/plan_context/simd/PLAN.md) on amd64 Linux and ARM64 Linux and macOS. Compare with scalar semantics and check the instructions on each. (ETC: 5, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2938aaef57a79b1539ed19b32f493, done: 2026-12-20T09:00:51.580002094-05:00)
- [x] Check the [linked amd64 XOR functions](docs/plan_context/metal/results.md) and the [ARM assembly leaf](docs/plan_context/arm64/results.md) against their decoded models. Reject changes missed by instruction searches. (ETC: 5, impact: 10, exposure: 10, upfront: 6, carrying: 3, id: 01a293ea904a70a2a94739a2be3c6454, done: 2026-12-20T10:16:22.856276479-05:00)
- Complete the [machine proofs](docs/plan_context/metal/PLAN.md) for scalar and SIMD paths on amd64 and ARM64, including documented Apple Silicon features and fallback dispatch. (impact: 10, exposure: 10, upfront: 10, carrying: 7, id: 01a293ea90d47de4ae53a4cc31708bf0)
