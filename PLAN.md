# PLAN

The fork maintainer owns these experiments in priority order. See [intent](INTENT.md) and the [qualification record for e08e7b451](docs/results.md).

## Verification and determinism

- [x] Bootstrap from pinned Nix inputs with bounded parallelism and isolated caches. Check AnTT, Bazel, model inputs, stage equality, clean rebuild cost and one complete test entry point. (impact: 10, exposure: 10, upfront: 9, carrying: 6, id: 01a28b24c31c7b6fa4c3d6e83c5d252f, done: 2026-12-19T03:14:58.784775145-05:00)
- [x] Check AnTT sequence inversion, canonicality and size. Obtain a proof-enabled Rattle program verdict, inspect axioms, run the caller and falsify a broken implementation. (impact: 10, exposure: 10, upfront: 9, carrying: 4, id: 01a28b24f73d7ed79e1fc9fa90747d93, done: 2026-12-18T23:42:07.774424041-05:00)
- [x] Document transferable proof, optimization and independent control practices with tested toolchain corrections. (impact: 5, exposure: 10, upfront: 3, carrying: 1, id: 01a28b24f7d47a79870d9a41c257113e, done: 2026-12-18T17:13:48.285921570-05:00)
- [x] Review fork documentation and data formats, preserve external schemas and verify the offline report. (impact: 5, exposure: 5, upfront: 2, carrying: 1, id: 01a28b4465217de3b89d3354c7fb25fb, done: 2026-12-18T17:28:22.132440017-05:00)

## Portability and determinism estimates

- [x] How hard is ARM support? Answer: AnTT on AArch64 Linux takes an estimated 1–3 person-weeks, first unverified scalar code 8–16 person-weeks, native self-hosting 9–18 person-months and verified parity 4–10+ person-years. (context: docs/plan_context/estimates.md, impact: 5, exposure: 5, upfront: 1, carrying: 1, id: 01a28b816c94712eb7944d4d1b15505f, done: 2026-12-18T18:34:04.989779359-05:00)
- [x] What would determinism cost? Answer: Estimate 2–4 person-weeks to reject effects in a small MIR subset, 2–5 person-days to prove one already specified pure result unique, 3–6 person-months to prove the subset sound and 9–24+ person-months for restricted concurrent trace guarantees. (context: docs/plan_context/estimates.md, impact: 10, exposure: 10, upfront: 1, carrying: 1, id: 01a28b816cbc75da8311d380f5365f29, done: 2026-12-18T18:34:05.072644677-05:00)

## Agent timing

- [x] Proved deterministic normal returns for glyph. Estimate 2–5 person-days. On 2026-12-19 EST the agent started at 10:59:52, passed the trial at 11:01:09 and finished the full suite at 11:24:15, taking 24m23s. (impact: 10, exposure: 5, upfront: 2, carrying: 1, id: 01a28f08404a73b38a45aecf79b78322, context: docs/plan_context/estimates.md, done: 2026-12-19T11:25:03.461120337-05:00)
- [x] How long would one agent take? Answer: Allow 20–45 minutes for another simple exact-contract proof, 12–36 hours for a small MIR restriction, 120–600 hours for its soundness proof, 4–16 hours for native ARM AnTT and 40–144 hours for initial ARM scalar code. Elapsed ranges include checks. Only the simple proof has a comparable measurement. (context: docs/plan_context/estimates.md, impact: 5, exposure: 5, upfront: 1, carrying: 1, id: 01a28f90ada0733ab25c6ef328e85eb7, done: 2026-12-19T13:29:53.421792986-05:00)

## Rebuild isolation

- [x] How can localized changes avoid broad rebuilds? Answer: The edited pilot reused 52 of 59 Bazel actions, isolated lab checks took 3–4 seconds with tools ready, and a trusted seed built stage 1 in 74 seconds. Start with component checks, then qualify narrower inputs and the separate development compiler. The follow-up implementation and [results](docs/plan_context/cadence/results.md) supersede this investigation. (impact: 10, exposure: 10, upfront: 3, carrying: 2, id: 01a28f949a3b7c4ea11390d9ff1e6916, context: docs/plan_context/rebuilds.md, done: 2026-12-19T13:40:43.106129419-05:00)
- [x] Implement [build isolation](docs/plan_context/cadence/PLAN.md) with component checks and a trusted development bootstrap backed by a clean reference path. (impact: 10, exposure: 10, upfront: 7, carrying: 4, id: 01a28fa669147ceb97104cf3d79e3fe0, done: 2026-12-19T22:43:16.046352379-05:00)

## Determinism milestones

- [ ] Start [MIR determinism](docs/plan_context/mir/PLAN.md) with the restricted direct-call subset after build qualification. (impact: 10, exposure: 10, upfront: 7, carrying: 4, id: 01a28fa6695273508800e9fdf7f35d2f)
