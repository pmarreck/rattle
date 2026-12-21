# PLAN

Scope the missing machine proofs first. The estimates below cover the investigation only.
The [MIR counterexample and linked stack guard](../domain/results.md#one-program-two-endings) supply the first evidence for the overflow investigation. Proving the resource premises for a verified executable and its startup remains open.
The [nested example](../runs/results.md#what-the-executable-adds) checks the stack demand against an actual ELF. A caller needs enough space even for the writes before the first guard. The [ARM experiment](../arm64/stack.md) tests a guard before any stack writes.
See [the missing backend premises](../runs/results.md#where-the-backend-theorem-stops) for the observation map and the gap between a permitted MIR explanation and a metered one.
The [first paired proof](results.md) covers the fixed application under disjoint linkage and successful initialization. Extracting it from the stream remains a trusted test.

## Verified executables
- [x] Match admitted MIR observations to the existing verified backend theorem and identify missing preconditions. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa69d78fe8046397b0e0826a6, done: 2026-12-20T18:12:12.144119607-05:00)
- Trace a verified baseline executable from entry to exit and account for startup, runtime calls and signals. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa8a27ee68a0f6b41a5df0c26)
- [x] Exhibit the immediate-overflow case and scope the resource proof needed to exclude it. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa9f4728eb5d601b49718801f, done: 2026-12-20T18:02:49.143972985-05:00)
- Identify proof obligations for optimized code, foreign interfaces and alternate targets. Keep uncovered paths outside the guarantee. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aab2b7bd6a699d60ce36ee538)
- Estimate per-target proof work and define a release check that rejects any artifact missing evidence. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aac827f14914822922ac841fb)
- Derive each frame cost from decoded backend instructions (1 h), prove a maximum over live acyclic call paths (1–2 h), and test altered layouts and sibling calls (1 h). Include stack writes before guards. (ETC: 4, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a295b186647db09fde25a93d9da30b)
- [x] Certify the [captured MIR projection](../runs/results.md#what-changed-after-inspecting-the-compiler-input). Check three serialized bodies (1–2 h), prove lookup agrees with the full linked crate map (1–2 h), then justify omission of unrelated declarations and startup statics (1–2 h). Reassess after the first decoded function. (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a295ba1dd57555a68580ce5de91c0c, done: 2026-12-21T01:23:59.524454969-05:00)
- [x] Prove the [startup stack threshold](launch.md) under explicit launch assumptions. Compare the amd64 result with the paired ARM allowance and test actual launches. (ETC: 1, impact: 10, exposure: 5, upfront: 5, carrying: 3, id: 01a29758bac879418ec73f4711b12905, done: 2026-12-21T02:21:58.127169719-05:00)
- Justify the [launch assumptions](launch.md) for the nested Linux executable. Specify the layout (10–25 min), prove the string scan for that layout (15–40 min) and account for mapping retries (15–40 min). Reassess after the first witness. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a29758bb0c78d28fcb9dd4a6cb6735)
