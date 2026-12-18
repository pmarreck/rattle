# PLAN

The fork maintainer owns these experiments in priority order. See [intent](INTENT.md).

## Verification and determinism

- [x] Record clean upstream 3237c1496bb7566637d2bacf51c67d8c984d4e56 (tree 9493ee9075eac51400db09d3dbdb5c37357a0a0f) and verify fork remotes and notices. (impact: 10, exposure: 10, upfront: 1, carrying: 1, id: 01a28b24c2df7a4b9ec3564f4796a133, done: 2026-12-18T16:53:05.576446489-05:00)
- [ ] Bootstrap from pinned Nix inputs with bounded parallelism and isolated caches. Check AnTT, Bazel, model inputs, stage equality, clean rebuild cost and one complete ./test. (impact: 10, exposure: 10, upfront: 9, carrying: 6, id: 01a28b24c31c7b6fa4c3d6e83c5d252f)
- [ ] Define observations and progress conditions. Prototype transitive effect rejection and relational proof with input, schedule and abort controls. (impact: 10, exposure: 10, upfront: 7, carrying: 3, id: 01a28b24c34c7877961f06c43a84fa0f)
- [ ] Pin the licensed PrintableBinary map, implement independent strict decoding and encoding, and test all bytes, boundaries, malformed sequences and deliberate mutations against real codecs. (impact: 10, exposure: 10, upfront: 5, carrying: 2, id: 01a28b24f6fc77c4979387020fb3dfca)
- [ ] Check AnTT sequence inversion, canonicality and size. Obtain a proof-enabled Rattle program verdict, inspect axioms, run the caller and falsify a broken implementation. (impact: 10, exposure: 10, upfront: 9, carrying: 4, id: 01a28b24f73d7ed79e1fc9fa90747d93)
- [ ] Relate measured operation counts and per-function complexity to a proved linear bound with explicit units and omissions. (impact: 5, exposure: 10, upfront: 6, carrying: 3, id: 01a28b24f76f7628b7d92786ea539b16)
- [ ] Reproduce a trusted x86 demo and evaluate bounded scheduling, weak memory, effects, replay and cost for deterministic testing. (impact: 10, exposure: 5, upfront: 8, carrying: 4, id: 01a28b24f7a178f8a305faeb38c56938)
- [ ] Document transferable proof, optimization and independent control practices with tested toolchain corrections. (impact: 5, exposure: 10, upfront: 3, carrying: 1, id: 01a28b24f7d47a79870d9a41c257113e)
