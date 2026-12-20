# PLAN

See the [first measurements](results.md). Estimates are agent work hours. See the [proof target and timing protocol](../soundness.md).

## Admitted programs and observations
- [x] Pin the checker version and map an accepted byte-returning example and a rejected choice to the actual MIR semantics. (ETC: 2, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a6be07a67a1867a3cc79c6b8e, done: 2026-12-20T08:04:55.526633656-05:00)
- [x] State the two-run claim for one entry point. Give a counterexample when an input changes. (ETC: 3, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a6f7473699403ea2d28ee10f2, done: 2026-12-20T08:04:55.707422169-05:00)
- [x] Enumerate operands and expressions (2 h) and statements and call targets (3 h). Make unsupported variants uninhabitable in the admission predicate. (ETC: 5, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a723e7def9bcc7df05c294cdc, done: 2026-12-20T09:45:52.353772552-05:00)
- [x] Specify typing and initialized reads (3 h) and local write targets (3 h). Cover unused pointer slots. (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a758a7122bf94b4bd99c8d27b, done: 2026-12-20T10:17:32.886629941-05:00)
- [x] Define unique call resolution (2 h), reachable closure (2 h) and a decreasing rank for acyclic calls (2 h). (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a79b575d79f9ebd3d22bc2cd3, done: 2026-12-20T09:45:52.638396046-05:00)
- [x] Define equality of live locals (3 h), parameters and continuations (3 h) and platform inputs (2 h). Permit irrelevant state to differ. (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a7b387debbb9d2cf429db5220, done: 2026-12-20T10:17:33.105134368-05:00)
- [x] Model normal and fault outcomes (2 h), aborts and resource bounds (2 h), and infinite executions and traces (2 h). (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a7c9e74ed85da3ebbed01a9e2, done: 2026-12-20T10:17:33.274951492-05:00)
- [x] Check inhabited examples (2 h) and reject a vacuous or overconstrained statement (2 h). Revise the first proof estimates. (ETC: 4, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a7e6374e89ec800cb6be18946, done: 2026-12-20T10:17:33.461823053-05:00)
