# PrintableBinary (`pb3b`) Verified Rattle Crate

This directory permanently preserves the proved `pb3b` PrintableBinary codec crate referenced in [docs/dogfood/printable_binary_report.md](../../../docs/dogfood/printable_binary_report.md) (Codex review finding P1-4).

## Contents

- [src/main.rt](src/main.rt): Rattle implementation of the canonical 256-byte PrintableBinary encoder/decoder (54 `#![bounded]` functions including `encode_byte`, `decode_glyph_raw`, `roundtrip_byte`, `decode_glyph_slice`, and streaming `encode_slice` with proved `O(1)` constant stack space + `O(n)` steps & memory traffic, plus `#[unbounded]` `decode_slice`).
- [specs/Lib.antt](specs/Lib.antt): Canonical 256-entry AnTT specification + streaming `encode_list` / `decode_one` / `decode_list` definitions matching [../character_map.txt](../character_map.txt) and [../../../docs/specs/printable_binary.md](../../../docs/specs/printable_binary.md).
- [proofs/Lib.antt](proofs/Lib.antt): AnTT proofs discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`, `decode_one_prefix`, `roundtrip_list` (arbitrary-length structural induction), `encode_list_injective`, truncation/invalid-input rejection theorems, and `roundtrip_byte-returns-clause-roundtrips`.
- [proofs/Invariants.antt](proofs/Invariants.antt): Supporting loop invariants and termination measures.
- [check.sh](check.sh): Reproducible replay script (positive proof + execution + 4 MFIC negative controls: spec corruption, `O(1)`→`O(n)` non-constant stack-space refusal, `O(1)` steps lie on `encode_slice`, and `cost mem_bytes { 0 }` lie on `encode_slice`).

## Exact Scope of What Is Proved vs. Open

- **Proved in AnTT (zero holes, zero axioms)**:
  - `roundtrip_256`: for every single byte `b < 256`, `decode_raw (encode_byte b) ≡ (true, b, len)`.
  - `encode_byte_injective`: for all `b1, b2 < 256` (all 65,536 ordered pairs of single-byte inputs), `encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`.
  - `decode_one_prefix`: full prefix-free property for EVERY byte `b < 256` and EVERY arbitrary trailing byte stream `rest : List ℕ`, `decode_one (encode_byte_list b ++ rest) ≡ Some (b, rest)`.
  - `roundtrip_list`: arbitrary-length stream round-trip by structural induction over ALL byte lists (`(xs : List ℕ) → AllBytes xs → decode_list (encode_list xs) ≡ Some xs`).
  - `encode_list_injective`: global stream injectivity across arbitrary-length byte lists (`encode_list xs ≡ encode_list ys → xs ≡ ys`).
  - Truncation & invalid-input rejection (`decode_one_empty`, `decode_one_trunc2`, `decode_one_trunc3`, `decode_one_invalid_ff`, `decode_list_trunc_fails`).
  - `roundtrip_byte-returns-clause-roundtrips`: the compiled Rattle `roundtrip_byte` function implements the proved spec.
  - `#![bounded]` resource contracts on **54 functions**, including `decode_glyph_slice` AND streaming `encode_slice(input: &[u8], out: &mut [u8]) -> usize` with **proved `O(1)` constant stack space (`cost space { 512 }`)**, exact linear CPU steps (`300 * len + 28`), and exact linear memory traffic (`4 * len`).
- **Verified by exhaustive finite differential check** ([../check.lua](../check.lua)):
  - All 65,536 two-byte sequences (`242,688` encoded bytes) round-trip with frozen SHA-256 `aae4926999eb642033763383ac6481e0952503f6ad09dfe605bcc78f38f56745`.
- **Open follow-up**:
  - Moving `decode_slice` (variable-stride `pos += d.consumed` loop) from `#[unbounded]` to `#![bounded]` once `bounded.rt` adopts mandatory `#[total]` loop measures, and linking `encode_slice`/`decode_slice` postconditions directly to `specs.encode_list`/`specs.decode_list`.

## Replay Command

```bash
# With `rattle` on PATH (e.g. from `nix build .#rattle`):
bash lab/codec/printable_binary/check.sh
```
