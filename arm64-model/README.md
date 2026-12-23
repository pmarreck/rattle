# arm64-model

Standalone, zero-dependency, hardened Lean 4.33.1 AArch64 reference machine
model (`A64.Machine`) and kernel-checked `by decide` test suite (`A64Test.Machine`).

Hardening guarantees enforced structurally:
- **Fail-closed unmapped memory**: unmapped `LDR`/`LDRB`/`STR`/`STRB`/`STP`/`LDP` return `StepResult.fault` (never silently returning `0`).
- **Strict 16-byte `SP` alignment**: `SP`-addressed instructions fault whenever `sp % 16 != 0`.
- **Darwin `x18` prohibition**: any instruction referencing `x18` faults immediately.

Built, audited with `lean --trust=0` + `#print axioms`, and mutation-tested offline via pure Nix:

```sh
nix build .#checks.x86_64-linux.lean-models
```
