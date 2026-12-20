# PLAN

See [actuals and revised estimates](results.md). Estimates here are agent work hours, with long builds recorded separately.

## Build isolation
- [x] Narrow the checker, compiler and Lean inputs and start clean builds. (ETC: 1, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa6909c73aaa156527b1cba4d97, done: 2026-12-19T14:00:39.868026673-05:00)
- [x] Pin the previous compiler for development and test rejection, fallback and fixed point equality. (ETC: 1.5, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa690cc703bb21098502fbf2195, done: 2026-12-19T15:22:51.533345895-05:00)
- [x] Isolate lab checks and test invalidation under local edits. (ETC: 1, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa690f27e3cbf1e60cf9f077dad, done: 2026-12-19T14:18:42.740068429-05:00)
- [x] Add repeatable private Bazel trials and confirm successful and failing edits, locking and independent clean verdicts. (ETC: 1.5, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa6911a70faac14496ca3b0a0e4, done: 2026-12-19T22:43:01.223232590-05:00)
- [x] Compare clean and seeded outputs, rebuild independently, exercise the full suite and publish results. (ETC: 1, impact: 10, exposure: 10, upfront: 4, carrying: 3, id: 01a28fa6914673199fd5bcc5c1834fbd, done: 2026-12-19T22:43:01.304527498-05:00)
