# PLAN

Scope the missing machine proofs first. The estimates below cover the investigation only.
The [MIR counterexample and linked stack guard](../domain/results.md#one-program-two-endings) supply the first evidence for the overflow investigation. Proving the resource premises for a verified executable and its startup remains open.

## Verified executables
- Match admitted MIR observations to the existing verified backend theorem and identify missing preconditions. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa69d78fe8046397b0e0826a6)
- Trace a verified baseline executable from entry to exit and account for startup, runtime calls and signals. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa8a27ee68a0f6b41a5df0c26)
- Exhibit the immediate-overflow case and scope the resource proof needed to exclude it. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa9f4728eb5d601b49718801f)
- Identify proof obligations for optimized code, foreign interfaces and alternate targets. Keep uncovered paths outside the guarantee. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aab2b7bd6a699d60ce36ee538)
- Estimate per-target proof work and define a release check that rejects any artifact missing evidence. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aac827f14914822922ac841fb)
