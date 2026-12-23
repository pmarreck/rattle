# PrintableBinary (`pb3b`) Verified Rattle Crate

This directory permanently preserves the proved `pb3b` PrintableBinary codec crate referenced in [docs/dogfood/printable_binary_report.md](../../../docs/dogfood/printable_binary_report.md) (Codex review finding P1-4).

## Contents

- [src/main.rt](src/main.rt): Rattle implementation of the canonical 256-byte PrintableBinary encoder/decoder (52 leaf/dispatch functions with `#![bounded]` resource contracts, `encode_byte`, `decode_glyph_raw`, `roundtrip_byte`, and slice loops `encode_slice` / `decode_slice`).
- [specs/Lib.antt](specs/Lib.antt): Canonical 256-entry AnTT specification matching [../character_map.txt](../character_map.txt) and [../../../docs/specs/printable_binary.md](../../../docs/specs/printable_binary.md).
- [proofs/Lib.antt](proofs/Lib.antt): AnTT proofs discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`, and `roundtrip_byte-returns-clause-roundtrips`.
- [proofs/Invariants.antt](proofs/Invariants.antt): Supporting invariant definitions.
- [check.sh](check.sh): Reproducible replay script (positive proof + execution + negative spec-corruption control).

## Exact Scope of What Is Proved vs. Open

- **Proved in AnTT (zero holes, zero axioms)**:
  - `roundtrip_256`: for every single byte `b < 256`, `decode_raw (encode_byte b) ≡ (true, b, len)`.
  - `encode_byte_injective`: for all `b1, b2 < 256` (all 65,536 ordered pairs of single-byte inputs), `encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`.
  - `roundtrip_byte-returns-clause-roundtrips`: the compiled Rattle `roundtrip_byte` function implements the proved spec.
  - `#![bounded]` resource contracts on all 52 leaf/dispatch functions (`encode_byte`, `decode_glyph_raw`, `is_passthrough`, etc.).
- **Verified by exhaustive finite differential check** ([../check.lua](../check.lua)):
  - All 65,536 two-byte sequences (`242,688` encoded bytes) round-trip with frozen SHA-256 `aae4926999eb642033763383ac6481e0952503f6ad09dfe605bcc78f38f56745`.
- **NOT yet formally proved in AnTT (open follow-up)**:
  - Arbitrary-length slice composition (`∀ slice, decode_slice(encode_slice(slice)) == Ok(slice)`) and formal invalid-UTF-8 / truncated-codeword rejection theorems on `decode_slice`.
  - `#![bounded]` resource contracts on the slice loops themselves (pending certified counting-loop support in `bounded.rt`, Codex P1-2).

## Replay Command

```bash
# With `rattle` on PATH (e.g. from `nix build .#rattle`):
bash lab/codec/printable_binary/check.sh
```
