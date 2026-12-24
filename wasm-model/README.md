# wasm-model

Imported from [Open Rattle](https://github.com/openrattleorg/rattle) (Apache-2.0). Standalone Lean 4.33.1 core `wasm32` reference model (`Wasm.*`)
and kernel-checked `by decide` test suite (`WasmTest.*`), covering binary
decoding, validation, instantiation, and total fuel-bounded small-step
execution with exact linear-memory bounds checking.

Built and audited offline via pure Nix:

```sh
nix build .#checks.x86_64-linux.lean-models
```
