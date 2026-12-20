# PLAN

Provisional agent work hours. See the [proof target and timing protocol](../soundness.md).

## From acceptance to the theorem
- Choose verified decision procedure or checked certificates (2 h). Specify the permitted trust boundary and failure behavior (3 h). (ETC: 5, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a973470a3860dfa418ea2e6a6)
- Relate decoded IDs and types (3 h) and nested statement traversal (4 h) to the semantic predicate. (ETC: 7, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a9aa771b88794b1c54d1cb8dc)
- Show local checks imply each rule premise (4 h) and prove that unsupported cases cannot produce evidence (4 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a9e2a758cbf039b57261f8f8a)
- Prove active and completed set invariants (4 h) and complete resolution of every reachable call (4 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa05173709551e91dff7a5de1)
- Bind the proof to the exact entry, units and options used by code generation (3 h). Refuse stale or substituted inputs (2 h). (ETC: 5, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa2637e659c918d24dfb8dc36)
- Compose acceptance with execution agreement and progress (2 h). Inspect assumptions, holes and native dependencies (2 h). (ETC: 4, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa3477b9cafc0e56bc58f843a)
- Recheck from a fresh cache, run adversarial controls and publish the theorem statement alongside all remaining assumptions. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937aa4d07d42a11aa352d9ecbc69)
