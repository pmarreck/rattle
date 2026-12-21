# PLAN

Provisional agent work hours. See the [proof target and timing protocol](../soundness.md).
[Read and assignment results](../domain/results.md#what-counts-as-agreement) cover equality and exclusion of choices. The [next proofs](../runs/results.md#what-antt-proves) cover initialization, byte constants, scalar operators and control flow under explicit premises. The general case still needs a proof that the admission check supplies those premises.

## Preservation by rule
- Prove constants and local reads (3 h), scalar equality (3 h) and preservation of initialization (2 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a800b7973ba83e0490c4ce3a8)
- Prove complement (2 h), bitwise operations (4 h) and comparisons across widths and signedness (4 h). Split each operator into its own lemma. (ETC: 10, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a82a575f58e1ce8777dfd804a)
- [x] Prove evaluation agreement (4 h), effect exclusion (4 h) and deterministic writes (4 h) against MIR denotation. (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a84587b3e9a53e776ef943ef0, done: 2026-12-20T10:17:33.634551049-05:00)
- [x] Derive sequencing (3 h), conditional agreement (3 h) and both branch cases (4 h). Mutate the condition. (ETC: 10, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a862570dd9d03d2bfd7be01c4, done: 2026-12-20T18:02:48.997924804-05:00)
- Treat block entry (3 h), nested exit depth (4 h) and return propagation (3 h). (ETC: 10, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a874274c6831365aa1c57601e)
- Establish unique callee lookup (3 h), argument agreement (3 h) and frame initialization (4 h). (ETC: 10, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a88cd7612ac9359efa8d56641)
- Prove call descent (4 h), composition over shared subgraphs (4 h) and caller result restoration (4 h). (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8a827df08b02841261fd3137)
- Check rule coverage (3 h), remove one premise at a time (3 h) and rerun with independent caches (2 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8b8b7edb8a5143a327c021fa)
