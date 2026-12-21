# PLAN

Provisional agent work hours. See the [proof target and timing protocol](../soundness.md).
The [first whole program](results.md) has an exact stack bound under a metered policy. The estimates below still cover generalizing to arbitrary admitted programs.

## From statements to runs
- Choose induction measures for nested syntax (4 h) and acyclic call depth (4 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8c437e809a093cdea220b25a)
- Lift expression and statement proofs to denotation (4 h), thread transitions (4 h) and machine observations (4 h). (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8d497beca2582d3c3baeb1e1)
- Relate entry states (4 h), compose matching finite prefixes (4 h) and prove equal normal returns (4 h). (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8e447b69854d4e3fbf0ba959)
- Exclude uninitialized reads (4 h), invalid control transfers (4 h) and reachable faults (4 h) or tighten admission. (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8eef70a4a7cb873725f7df3c)
- Prove bounded call depth (4 h), per-body progress (4 h) and return under explicit sufficient resources (4 h). (ETC: 12, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a8f8e7b45950a8eb879c5f87f)
- Analyze stack and table bounds (4 h), possible resource aborts (3 h) and a low-resource counterexample (3 h). (ETC: 10, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a90697907b4d932ef49685cda)
- Rule out unaccounted infinite runs (4 h) and distinguish trace agreement from completion (4 h). (ETC: 8, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a90e470fb89c063d0445c1564)
- Combine the theorems (3 h) and check an actual returning witness plus a changed-input counterexample (3 h). (ETC: 6, impact: 10, exposure: 5, upfront: 6, carrying: 3, id: 01a2937a93a777448b14d05111cfcac2)
