# PLAN

See the [measurement record](results.md) for the first packed-byte operation.
Keep correctness and speed separate. Compare CPU time or instructions for the
same workload on the same processor after the proof and runtime checks pass.

## Packed byte XOR
- [x] Prove equality to the scalar operation for each lane of the MIR vector plan. (ETC: 1, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a2938aafdb7ceb829ff4642f6736b8, done: 2026-12-20T08:04:55.025099010-05:00)
- [x] Check the Rattle contract and executable on amd64. Inspect the packed instruction and reject an OR substitution. (ETC: 2, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a2938ab08679c29c988a5c0368897a, done: 2026-12-20T08:25:01.785016297-05:00)
- [x] Check native NEON against a scalar oracle on both ARM systems and inspect the kernel. Record time in the ARM worktree. (ETC: 1, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a2938ab1527bcfbf892731173d05c8, done: 2026-12-20T08:23:50.303357340-05:00)
- Compare two NEON halves (1 h), test tails and alignment (2 h) and measure CPU cost (2 h). (ETC: 5, impact: 5, exposure: 5, upfront: 4, carrying: 3, id: 01a2938ab1b27522b50de424bcf1cc06)
- Model vector loads, stores, masks and shuffles. Prove lane order, memory bounds and aliasing before widening admission. Estimate per operation after the first end-to-end vector proof. (impact: 10, exposure: 5, upfront: 8, carrying: 5, id: 01a2938ab242708885d5b183794e4f72)
- Extend ARM instruction semantics and verified lowering to Advanced SIMD. Gate optional Apple extensions on OS capabilities and prove the fallback gives the same result. (impact: 10, exposure: 5, upfront: 9, carrying: 5, id: 01a2938ab2c57c4a959e34e5a10c9a49)
- [x] Check a 32-byte amd64 operation against the scalar oracle and two independent 16-byte results. Verify YMM use. (ETC: 1, impact: 10, exposure: 5, upfront: 2, carrying: 1, id: 01a2938e2254748b975a5ed57defb941, done: 2026-12-20T08:25:01.691452581-05:00)
