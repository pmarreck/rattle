# PLAN

The fork maintainer owns these experiments in priority order. See [intent](INTENT.md) and the [qualification record for e08e7b451](docs/results.md).

## Verification and determinism

- [x] Bootstrap from pinned Nix inputs with bounded parallelism and isolated caches. Check AnTT, Bazel, model inputs, stage equality, clean rebuild cost and one complete test entry point. (impact: 10, exposure: 10, upfront: 9, carrying: 6, id: 01a28b24c31c7b6fa4c3d6e83c5d252f, done: 2026-12-19T03:14:58.784775145-05:00)
- [x] Check AnTT sequence inversion, canonicality and size. Obtain a proof-enabled Rattle program verdict, inspect axioms, run the caller and falsify a broken implementation. (impact: 10, exposure: 10, upfront: 9, carrying: 4, id: 01a28b24f73d7ed79e1fc9fa90747d93, done: 2026-12-18T23:42:07.774424041-05:00)

## Portability and determinism estimates


## Agent timing

- [x] Proved deterministic normal returns for glyph. Estimate 2–5 person-days. On 2026-12-19 EST the agent started at 10:59:52, passed the trial at 11:01:09 and finished the full suite at 11:24:15, taking 24m23s. (impact: 10, exposure: 5, upfront: 2, carrying: 1, id: 01a28f08404a73b38a45aecf79b78322, context: docs/plan_context/estimates.md, done: 2026-12-19T11:25:03.461120337-05:00)
- [x] How long would one agent take? Answer: Allow 20–45 minutes for another simple exact-contract proof, 12–36 hours for a small MIR restriction, 120–600 hours for its soundness proof, 4–16 hours for native ARM AnTT and 40–144 hours for initial ARM scalar code. Elapsed ranges include checks. Only the simple proof has a comparable measurement. (context: docs/plan_context/estimates.md, impact: 5, exposure: 5, upfront: 1, carrying: 1, id: 01a28f90ada0733ab25c6ef328e85eb7, done: 2026-12-19T13:29:53.421792986-05:00)

## Rebuild isolation

- [x] How can localized changes avoid broad rebuilds? Answer: The edited pilot reused 52 of 59 Bazel actions, isolated lab checks took 3–4 seconds with tools ready, and a trusted seed built stage 1 in 74 seconds. Start with component checks, then qualify narrower inputs and the separate development compiler. The follow-up implementation and [results](docs/plan_context/cadence/results.md) supersede this investigation. (impact: 10, exposure: 10, upfront: 3, carrying: 2, id: 01a28f949a3b7c4ea11390d9ff1e6916, context: docs/plan_context/rebuilds.md, done: 2026-12-19T13:40:43.106129419-05:00)
- [x] Implement [build isolation](docs/plan_context/cadence/PLAN.md) with component checks and a trusted development bootstrap backed by a clean reference path. (impact: 10, exposure: 10, upfront: 7, carrying: 4, id: 01a28fa669147ceb97104cf3d79e3fe0, done: 2026-12-19T22:43:16.046352379-05:00)

## Determinism milestones

- [x] Implemented the opt-in [MIR restriction](docs/plan_context/mir/PLAN.md) for the restricted direct-call subset. [Measured 45m12s](docs/plan_context/mir/results.md) including full acceptance. (impact: 10, exposure: 10, upfront: 7, carrying: 4, id: 01a28fa6695273508800e9fdf7f35d2f, done: 2026-12-19T23:28:59.703989099-05:00)
- [ ] Define [admitted MIR and equivalent inputs](docs/plan_context/domain/PLAN.md). State exactly which outcomes count as equal, including the assumptions on resources and the environment. (ETC: 40, impact: 10, exposure: 5, upfront: 8, carrying: 4, id: 01a28fad750f7493865be797a104cb86)
- Prove [preservation for each admitted rule](docs/plan_context/rules/PLAN.md) in AnTT, including both branches and transitively resolved calls. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75447730bad921eaf1e732c5)
- Lift the rule proofs to [whole MIR executions](docs/plan_context/runs/PLAN.md). Prove agreement on normal returns, then establish progress and account for faults and resource aborts. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75797a55abd513aabd1ddaa6)
- Establish [formal soundness of the implemented restriction](docs/plan_context/admission/PLAN.md). Connect acceptance of the exact MIR to the proved domain and check the composed theorem independently. (ETC: 40, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75ae7a78a79949e40bead0e4)
- Scope [executable determinism](docs/plan_context/transport/PLAN.md) for the verified baseline. Identify gaps in runtime, resource and target assumptions before estimating the machine proof. (ETC: 12, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2937c0c51732c9f94fcca0f551da9)
- Extend the restriction to [larger crates](docs/plan_context/crates/PLAN.md) one proved feature at a time. Budget engineering separately from renewed proofs. (ETC: 60, impact: 5, exposure: 5, upfront: 7, carrying: 5, id: 01a2937c0d637a1fbf9fe8b9743339e1)
- Prove one [two-worker reduction](docs/plan_context/reduction/PLAN.md) independent of scheduling under explicit synchronization and progress assumptions. (ETC: 72, impact: 5, exposure: 5, upfront: 8, carrying: 4, id: 01a2937c0e487cf0a517abf2b351c561)
- Generalize to [concurrent traces and outcomes](docs/plan_context/traces/PLAN.md) under weak memory and fixed environment replies, including aborts and divergence. (ETC: 900, impact: 5, exposure: 5, upfront: 10, carrying: 7, id: 01a2937c0f29742d8d4fb97cbe0ab346)
- Require [end-to-end evidence](docs/plan_context/soundness.md#extending-the-guarantee) for every supported deterministic compilation path. Keep unproved paths closed. Estimate coverage after the first verified executable. (impact: 10, exposure: 10, upfront: 10, carrying: 6, id: 01a2937c103571f1b34e467f48493d3e)

## ARM compatibility

- [x] Qualify [native AnTT on macOS and Linux ARM64](docs/plan_context/arm/PLAN.md) with positive proofs and refusal controls on each system. [42m06s including the x86 regression suite](docs/plan_context/arm/results.md). (ETC: 6, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2937c10fb7e6ca41dd23811cab133, done: 2026-12-20T08:23:50.212489216-05:00)
- After both checker runs, scope Linux ELF and macOS Mach-O targets separately. Test scalar returns and cross-function calls on each before self-hosting and machine proofs. (context: docs/plan_context/arm-targets.md, impact: 5, exposure: 5, upfront: 9, carrying: 6, id: 01a2937c124477f29e4570ceb8de66e5)

## SIMD

- [x] Qualify [packed byte XOR](docs/plan_context/simd/PLAN.md) on amd64 Linux and ARM64 Linux and macOS. Compare with scalar semantics and check the instructions on each. (ETC: 5, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a2938aaef57a79b1539ed19b32f493, done: 2026-12-20T09:00:51.580002094-05:00)
- [x] Check the [linked amd64 XOR functions](docs/plan_context/metal/results.md) and the [ARM assembly leaf](docs/plan_context/arm64/results.md) against their decoded models. Reject changes missed by instruction searches. (ETC: 5, impact: 10, exposure: 10, upfront: 6, carrying: 3, id: 01a293ea904a70a2a94739a2be3c6454, done: 2026-12-20T10:16:22.856276479-05:00)
- Complete the [machine proofs](docs/plan_context/metal/PLAN.md) for scalar and SIMD paths on amd64 and ARM64, including documented Apple Silicon features and fallback dispatch. (impact: 10, exposure: 10, upfront: 10, carrying: 7, id: 01a293ea90d47de4ae53a4cc31708bf0)
