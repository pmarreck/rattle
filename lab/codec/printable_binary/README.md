# PrintableBinary (`pb3b`) Verified Rattle Crate

This directory permanently preserves the proved `pb3b` PrintableBinary codec crate referenced in [docs/dogfood/printable_binary_report.md](../../../docs/dogfood/printable_binary_report.md) (Codex review finding P1-4).

## Contents

- [src/main.rt](src/main.rt): Rattle implementation of the canonical 256-byte PrintableBinary encoder/decoder (55 functions with checked cost limits, including `encode_byte`, `decode_glyph_raw`, `roundtrip_byte`, `decode_glyph_slice`, and streaming `encode_slice` and `decode_slice`, with checked limits of `O(1)` stack space and `O(n)` steps and memory traffic). `decode_glyph` is `#[unbounded]`. Cost limits are checked and not yet proved: the compiler works out the counts, and AnTT checks only that they fit ([what is missing](../../../docs/plan_context/cost/proving_the_count.md)).
- [specs/Lib.antt](specs/Lib.antt): Canonical 256-entry AnTT specification + streaming `encode_list` / `decode_one` / `decode_list` definitions transcribed from [../character_map.txt](../character_map.txt) and [../../../docs/specs/printable_binary.md](../../../docs/specs/printable_binary.md). The check compares the 256 entries with the published map.
- [proofs/Lib.antt](proofs/Lib.antt): AnTT proofs discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`, `decode_one_prefix`, `roundtrip_list` (arbitrary-length structural induction), `encode_list_injective`, truncation/invalid-input rejection theorems, and `roundtrip_byte-returns-clause-roundtrips`.
- [proofs/Stream.antt](proofs/Stream.antt): one turn of the encoder's loop and one of the decoder's, against the specification.
- [proofs/Invariants.antt](proofs/Invariants.antt): Supporting loop invariants and termination measures.
- [published_map.lua](published_map.lua): writes one theorem for each entry of the published [character map](../character_map.txt), which has to agree with the specification.
- [check.sh](check.sh): proves the crate and runs it, and then tries 13 changes that have to be refused: a wrong entry in the specification or in the published map, a stack that grows, four false cost limits, and six programs that do the wrong thing. For four of the six, the changed function of a twin, with the same branches and the right value, has to pass a trial proof. These programs and their twins get higher cost limits, so that only the result is left to refuse.

## Exact Scope of What Is Proved vs. Open

- **Proved in AnTT (zero holes, zero axioms)**:
  - `roundtrip_256`: for every single byte `b < 256`, `decode_raw (encode_byte b) ≡ (true, b, len)`.
  - `encode_byte_injective`: for all `b1, b2 < 256` (all 65,536 ordered pairs of single-byte inputs), `encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`.
  - `decode_one_prefix`: full prefix-free property for EVERY byte `b < 256` and EVERY arbitrary trailing byte stream `rest : List ℕ`, `decode_one (encode_byte_list b ++ rest) ≡ Some (b, rest)`.
  - `roundtrip_list`: arbitrary-length stream round-trip by structural induction over ALL byte lists (`(xs : List ℕ) → AllBytes xs → decode_list (encode_list xs) ≡ Some xs`).
  - `encode_list_injective`: global stream injectivity across arbitrary-length byte lists (`encode_list xs ≡ encode_list ys → xs ≡ ys`).
  - Four `decode_one` examples reject an absent, truncated or invalid glyph. One `decode_list` example rejects a truncated stream (`decode_one_empty`, `decode_one_trunc2`, `decode_one_trunc3`, `decode_one_invalid_ff`, `decode_list_trunc_fails`).
  - `roundtrip_byte-returns-clause-roundtrips`: the Rattle source function `roundtrip_byte` always returns true.
  - **What the Rattle slice functions write, for every input within their limits:**
    - `encode_slice` leaves exactly `encode_list input` at the front of the buffer, returns its length, and changes nothing after it.
    - `decode_slice` accepts exactly the inputs that `decode_list` accepts. It then has those bytes at the front of the buffer, returns their number, and changes nothing after them.
    - `encoded_input_decodes`: the decoder's size limit covers all that the encoder can write, and decoding gives the input back.
  - The encoder takes fewer than 1,000,000 bytes and a buffer three times as large. The decoder takes fewer than 3,000,000 bytes and a buffer as large as its input.
- **Checked, and not proved**:
  - Cost limits on 55 functions, including `decode_glyph_slice` and streaming `encode_slice(input: &[u8], out: &mut [u8]) -> usize` with `O(1)` space (`cost space { 512 }`), linear steps (`300 * len + 28`) and linear memory traffic (`4 * len`).
- **Tested apart from this crate**: a Lua reference codec round-trips all 65,536 two-byte sequences ([../check.lua](../check.lua)). That test does not run this crate or its specification.
- **Open follow-up**:
  - When the decoder refuses an input, `err_pos` lies within the input. It isn't promised to be the first bad glyph, and nothing is promised about `len` or the bytes written before.
  - That the decoder accepts only what the encoder would write.
  - There is no command-line program, and nothing for input of any size.
  - These are proofs about the Rattle source. The native self-test is a build without proofs.

Until December 24, 2026 the contracts of the two slice functions gave only lengths. A `decode_slice` that returned a zero for every single byte passed all checks, and so did one that spoiled the third byte of four. Both are among the controls now.

## Replay Command

```bash
# First build the compiler, put `rattle` on PATH, and run in rattle/:
#   bazel test --jobs=4 //tests/prover:bounded_test
bash lab/codec/printable_binary/check.sh
```
