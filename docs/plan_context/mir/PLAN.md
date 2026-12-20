# PLAN

Estimates are agent work hours. See [actuals and revisions](results.md), the [original ranges](../estimates.md) and [build measurements](../cadence/results.md). Larger proposals below remain provisional.

## Determinism
- [x] Inventory operations and design a closed subset over actual MIR. Define the return observation and omitted effects. (ETC: 2, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa6917e7e0db28fee0a47c9540a, done: 2026-12-19T22:45:54.877688505-05:00)
- [x] Implement transitive direct-call analysis with fail-closed controls for unsupported statements and cycles. (ETC: 3, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa691a87706ba5ff94e0888d8d2, done: 2026-12-19T22:58:10.695744240-05:00)
- [x] Integrate the typed adapter with compilation and test allowed and refused programs. (ETC: 3, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa691d47a1ca6116d822fac46eb, done: 2026-12-19T23:01:19.706107309-05:00)
- [x] Verify emitted results and diagnostics, measure actuals and revise the next estimates. (ETC: 2, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa6920278a0a95e04da234b31a0, done: 2026-12-19T23:28:59.609017437-05:00)

## Larger crates

- Larger crates. Revisit after measuring false rejections on the restricted corpus. Resolve generic calls, traits and drops. (ETC: 16, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a28fad74037793beceeb5ecc93c431)
- Prove or reject local mutation and aliases. Test with the byte codec. (ETC: 16, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad745a7786995112400c8c5e35)
- Version effect summaries, invalidate them on dependency changes and recheck specialization. (ETC: 16, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad74957ca9b5c30e40b16e054a)
- Check diagnostics and negative fixtures across libraries. (ETC: 12, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad74db7a4eb98884c955c55f5a)

## Soundness

- Small MIR soundness. Freeze admitted syntax and formalize state equivalence before attempting preservation. (ETC: 40, impact: 10, exposure: 5, upfront: 8, carrying: 4, id: 01a28fad750f7493865be797a104cb86)
- Prove deterministic expressions, branches and calls, breaking each rule into a lemma when the syntax is fixed. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75447730bad921eaf1e732c5)
- Compose preservation over executions and analyze progress with explicit resource bounds. (ETC: 80, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75797a55abd513aabd1ddaa6)
- Connect the policy checker to the admitted syntax and try falsifying the theorem. (ETC: 40, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75ae7a78a79949e40bead0e4)

## Concurrency

- Concurrent reduction. Specify two workers, bounded arithmetic and the synchronization protocol. (ETC: 12, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad75e3709e9bdccd6e5826abb3)
- Prove update linearization, join visibility and schedule-independent results. Refute last-writer agreement. (ETC: 36, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad761276aaa90453eb930a7aac)
- Check completion under stated fairness and resource assumptions with varied schedules. (ETC: 24, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad763d7169ab03abd28de283f9)
- If the reduction works, restrict protocol classes and formalize environment replies and observed prefixes. (ETC: 150, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad76627846b35df94d6560458a)
- Develop weak-memory refinement and trace-preservation proofs for the chosen class. (ETC: 300, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad7689748ea607f4aa310cfaa3)
- Address fairness, abort and divergence cases for that class. (ETC: 250, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad76bd7a609288fbfb4edca1f9)
- Check backend transport and adversarial controls before proposing any reusable guarantee. (ETC: 200, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad76e870c0be1646e732d33814)

## Possible next experiment

- Try one concrete generic identity and counterexamples before estimating trait resolution. See [sub-estimates](results.md#possible-next-experiment). (ETC: 2, impact: 5, exposure: 5, upfront: 3, carrying: 2, id: 01a291a28cfb7bd5b94a59364f8028aa)
