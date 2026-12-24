# PrintableBinary (`pb3b`) Verified Rattle Crate

This directory permanently preserves the proved `pb3b` PrintableBinary codec crate referenced in [docs/dogfood/printable_binary_report.md](../../../docs/dogfood/printable_binary_report.md) (Codex review finding P1-4).

## Contents

- [src/main.rt](src/main.rt): Rattle implementation of the canonical 256-byte PrintableBinary encoder/decoder (55 functions with checked cost limits, including `encode_byte`, `decode_glyph_raw`, `roundtrip_byte`, `decode_glyph_slice`, and streaming `encode_slice` and `decode_slice`, with checked limits of `O(1)` stack space and `O(n)` steps and memory traffic). `decode_glyph` is `#[unbounded]`. Cost limits are checked and not yet proved: the compiler works out the counts, and AnTT checks only that they fit ([what is missing](../../../docs/plan_context/cost/proving_the_count.md)).
- [specs/Lib.antt](specs/Lib.antt): Canonical 256-entry AnTT specification + streaming `encode_list` / `decode_one` / `decode_list` definitions transcribed from [../character_map.txt](../character_map.txt) and [../../../docs/specs/printable_binary.md](../../../docs/specs/printable_binary.md). No automatic check compares them.
- [proofs/Lib.antt](proofs/Lib.antt): AnTT proofs discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`, `decode_one_prefix`, `roundtrip_list` (arbitrary-length structural induction), `encode_list_injective`, truncation/invalid-input rejection theorems, and `roundtrip_byte-returns-clause-roundtrips`.
- [proofs/Invariants.antt](proofs/Invariants.antt): Supporting loop invariants and termination measures.
- [check.sh](check.sh): Reproducible replay script (positive proof + execution + 6 MFIC negative controls: spec corruption, `O(1)`→`O(n)` non-constant stack-space refusal, and false `O(1)` steps and `cost mem_bytes { 0 }` on both `encode_slice` and `decode_slice`).

## Exact Scope of What Is Proved vs. Open

- **Proved in AnTT (zero holes, zero axioms)**:
  - `roundtrip_256`: for every single byte `b < 256`, `decode_raw (encode_byte b) ≡ (true, b, len)`.
  - `encode_byte_injective`: for all `b1, b2 < 256` (all 65,536 ordered pairs of single-byte inputs), `encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`.
  - `decode_one_prefix`: full prefix-free property for EVERY byte `b < 256` and EVERY arbitrary trailing byte stream `rest : List ℕ`, `decode_one (encode_byte_list b ++ rest) ≡ Some (b, rest)`.
  - `roundtrip_list`: arbitrary-length stream round-trip by structural induction over ALL byte lists (`(xs : List ℕ) → AllBytes xs → decode_list (encode_list xs) ≡ Some xs`).
  - `encode_list_injective`: global stream injectivity across arbitrary-length byte lists (`encode_list xs ≡ encode_list ys → xs ≡ ys`).
  - Four `decode_one` examples reject an absent, truncated or invalid glyph. One `decode_list` example rejects a truncated stream (`decode_one_empty`, `decode_one_trunc2`, `decode_one_trunc3`, `decode_one_invalid_ff`, `decode_list_trunc_fails`).
  - `roundtrip_byte-returns-clause-roundtrips`: the Rattle source function `roundtrip_byte` always returns true.
- **Checked, and not proved**:
  - Cost limits on 55 functions, including `decode_glyph_slice` and streaming `encode_slice(input: &[u8], out: &mut [u8]) -> usize` with `O(1)` space (`cost space { 512 }`), linear steps (`300 * len + 28`) and linear memory traffic (`4 * len`).
- **Tested apart from this crate**: a Lua reference codec round-trips all 65,536 two-byte sequences ([../check.lua](../check.lua)). That test does not run this crate or its specification.
- **Not proved: what the Rattle slice functions write.** A `decode_slice` changed to return a zero byte for one-byte inputs still passes the contracts, the theorem check and the native self-test.
- **Open follow-up**:
  - Linking the postconditions of `encode_slice` and `decode_slice` to `specs.encode_list`/`specs.decode_list`.

## Replay Command

```bash
# First build the compiler, put `rattle` on PATH, and run in rattle/:
#   bazel test --jobs=4 //tests/prover:bounded_test
bash lab/codec/printable_binary/check.sh
```
