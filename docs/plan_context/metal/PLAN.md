# PLAN

See the [binary evidence](results.md), [ARM leaf](../arm64/results.md) and [whole-execution criteria](../soundness.md). Hours are estimates for first experiments. Re-estimate after each before extending the instruction set.

## Machine proofs

- Relate one decoded amd64 vector operation to upstream dispatch. Locate the handler (1 h), prove the register update (2 h) and test an operand change (1 h). (ETC: 4, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea9199735e8dd4c6f478ecd38d)
- Prove fetch and PC advance for one linked instruction (2 h), compose two steps (2 h) and check register preservation (2 h). Then estimate both complete paths. (ETC: 6, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea93147b178c4fa4d867440544)
- On ARM64 compare one load against an independent A64 specification (2 h), express its memory and fault conditions (2 h), then prove the store frame condition (2 h). Revisit the decoder and return on both operating systems. (ETC: 6, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea940973deb00abb22c5d14ff6)
- Trace an Apple arm64e signed return in a linked binary (1 h), check its platform and feature assumptions (1 h) and model both return and authentication failure (2 h). Record unavailable OS or toolchain support. (ETC: 4, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea94e474b19b5d11c56071857e)
- Inventory documented Apple-specific instructions (1 h), separate them from optional Arm instructions (1 h) and exercise feature selection with a portable fallback (2 h). Require a specification and refinement proof before enabling each path. (ETC: 4, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea96057609b1929ba7f699582b)
- Connect a real compiler artifact to its exact MIR (2 h), symbol addresses (1 h) and runtime entry and exit assumptions (2 h). Use those results to estimate complete proofs separately for ELF and Mach-O. (ETC: 5, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a293ea96f770fc82d61fa4fe750d61)
