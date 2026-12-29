# PrintableBinary (`pb3b`) Verified Rattle Crate

If a program uses PrintableBinary text as a database key, two different keys for
one file would be a bug. An encoder can pass every round trip and still have
a decoder that accepts extra spellings. The new guarantee goes both ways.
Every list of bytes has an encoding, and every accepted spelling is exactly
what the encoder writes for those bytes.

For example, the encoding of `A` is the single byte `41`. In a test we let
both the decoder and its specification accept `C2 80` as a second spelling.
The earlier proofs still passed, including the 256 map entries. The new proof
failed on the row for `C2`. The test changes a copy. The actual decoder
rejects `C2 80`.

The [original report](../../../docs/dogfood/printable_binary_report.md)
describes an earlier version of this codec.

## Contents

- [src/main.rt](src/main.rt) implements the PrintableBinary mapping. There are 56 functions with cost clauses, including `decode_glyph`. The self-test in `main` has no cost limit. See [how the compiler checks a cost](../../../docs/plan_context/cost/proving_the_count.md).
- [specs/Lib.antt](specs/Lib.antt): Canonical 256-entry AnTT specification + streaming `encode_list` / `decode_one` / `decode_list` definitions transcribed from [../character_map.txt](../character_map.txt) and [../../../docs/specs/printable_binary.md](../../../docs/specs/printable_binary.md). The check compares the 256 entries with the published map.
- [proofs/Lib.antt](proofs/Lib.antt): AnTT proofs discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`, `decode_one_prefix`, `roundtrip_list` (arbitrary-length structural induction), `encode_list_injective`, truncation/invalid-input rejection theorems, and `roundtrip_byte-returns-clause-roundtrips`.
- [proofs/Canonical.antt](proofs/Canonical.antt) proves that a successful decoder step consumes exactly the encoding of the byte it returns.
- [proofs/Stream.antt](proofs/Stream.antt): one turn of the encoder's loop and one of the decoder's, against the specification.
- [proofs/Invariants.antt](proofs/Invariants.antt): Supporting loop invariants and termination measures.
- [published_map.lua](published_map.lua) writes one theorem for each entry of the [character map](../character_map.txt). Its `rows` mode generates the reverse proof cases. If the decoder changes branch order, the generator may need to change too. AnTT checks the generated cases against the specification.
- [check.sh](check.sh) checks the source proofs and runs a separate native self-test built with `--unproved`. It requires 21 changes to be refused. Two change the specification or the published map. One lets the decoder and specification agree on a second spelling. One makes the stack grow. Seven lower cost limits, including all three limits on `decode_glyph`. Ten give wrong answers. For six of those ten the script also checks that a version with the same branches and the right answer passes a trial proof. The wrong programs and their twins get higher cost limits so the checks can focus on the result.

## Exact Scope of What Is Proved vs. Open

- **Proved in AnTT**
  - `roundtrip_256`: for every single byte `b < 256`, `decode_raw (encode_byte b) ≡ (true, b, len)`.
  - `encode_byte_injective`: for all `b1, b2 < 256` (all 65,536 ordered pairs of single-byte inputs), `encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`.
  - `decode_one_prefix`: full prefix-free property for EVERY byte `b < 256` and EVERY arbitrary trailing byte stream `rest : List ℕ`, `decode_one (encode_byte_list b ++ rest) ≡ Some (b, rest)`.
  - `roundtrip_list`: arbitrary-length stream round-trip by structural induction over ALL byte lists (`(xs : List ℕ) → AllBytes xs → decode_list (encode_list xs) ≡ Some xs`).
  - `encode_list_injective`: global stream injectivity across arbitrary-length byte lists (`encode_list xs ≡ encode_list ys → xs ≡ ys`).
  - `accepted_exactly` proves that `decode_list input ≡ Some bs` holds exactly when `bs` is a list of bytes and `encode_list bs ≡ input`. There is no validity assumption on `input`. By `one_spelling`, two accepted inputs with the same decoded bytes must be identical.
  - `decoded_prefix` composes the two slice contracts on the bytes actually written. It proves success, the byte count, the contents and preservation of the unused tail when the decoder gets the encoded prefix and enough output space. In the other direction, `reencoded_prefix` requires an encoder call meeting its contract. A successful decode can produce too many bytes for this encoder.
  - Four `decode_one` examples reject an absent, truncated or invalid glyph. One `decode_list` example rejects a truncated stream (`decode_one_empty`, `decode_one_trunc2`, `decode_one_trunc3`, `decode_one_invalid_ff`, `decode_list_trunc_fails`).
  - `roundtrip_byte-returns-clause-roundtrips`: the Rattle source function `roundtrip_byte` always returns true.
  - **What the Rattle slice functions write, for every input within their limits:**
    - `encode_slice` leaves exactly `encode_list input` at the front of the buffer, returns its length, and changes nothing after it.
    - `decode_slice` accepts exactly the inputs that `decode_list` accepts. It then has those bytes at the front of the buffer, returns their number, and changes nothing after them.
    - On failure, `first_bad` identifies the first glyph that cannot be decoded. The zero-based input offset `err_pos` points to the **start** of that glyph, even if the problem is a missing last byte. The first `len` bytes of the output are the exact decoding of the input before that offset. The rest of the output buffer is unchanged.
    - On either return, `len` fits the output buffer. On failure, `len ≤ err_pos ≤ 3 * len`. An error at the start gives an empty prefix.
    - `find_failure` and `stuck_unique` prove that every refused input has exactly one such offset and decoded prefix. `stuck_rejects` proves that an input with such a split cannot succeed.
    - `encoded_input_decodes`: the decoder's size limit covers all that the encoder can write, and decoding gives the input back.
    - For an input of `n` bytes, the encoder writes at least `n` and at most `3 * n` bytes. A successful decode of `n` bytes writes `m` bytes with `m ≤ n ≤ 3 * m`. A nonempty input therefore gives nonempty output in either successful call.
    - The encoder promises that decoding the written prefix gives the original bytes. The decoder's `canonical` postcondition says that encoding its written prefix with `encode_list` reproduces the entire input.
  - The encoder takes fewer than 1,000,000 bytes and a buffer three times as large. The decoder takes fewer than 3,000,000 bytes and a buffer as large as its input.
- **Step and traffic proofs for the slice loops**
  - For `n` input bytes, AnTT proves upper bounds of `300 * n + 28` abstract steps for `encode_slice` and `1110 * n + 75` for `decode_slice`. Both [proofs](proofs/Rows.antt) limit explicit loads and stores to `4 * n` bytes of traffic, including requests that fault. The link checks the helper bodies.
  - These are bounds on one call in the x86-64 Linux MIR interpreter. The abstract space limits of 512 and 784 bytes still rely on the compiler's count. The [report](../costs/pb3b.tsv) also leaves two step limits to that count, `decode_glyph_slice` and `decode_glyph`. There is no bound here on processor instructions, time, heap or native stack use. [Reproduce the reports and try an extra read](../costs/README.md).
- **Tested apart from this crate**: a Lua reference codec round-trips all 65,536 two-byte sequences ([../check.lua](../check.lua)). That test does not run this crate or its specification.
- **Open follow-up**:
  - The crate has a self-test. It has no command-line tool for streaming files of arbitrary size.
  - These are proofs about the Rattle source. The native self-test is a build without proofs.

Until December 24, 2026 the contracts of the two slice functions gave only lengths. A `decode_slice` that returned a zero for every single byte passed all checks, and so did one that spoiled the third byte of four. Both are among the controls now.

## Two Bytes Written, Three Bytes Consumed

Suppose a file ends with an incomplete character. The decoder needs to
tell you both how much of your output buffer is good and where the
problem starts in the file. Those numbers can differ.

| Input in hex | Offset from zero | Decoded byte in hex |
| --- | --- | --- |
| `C2 B7` | 0 | `00` |
| `41` | 2 | `41` |
| `E2 90` | 3 | Incomplete glyph |

For this input `decode_slice` returns `ok = false`, `len = 2` and
`err_pos = 3`. The [proof](proofs/Lib.antt) calls the example
`bad_at_three`. The native self-test checks the two output bytes and
also checks that the unused bytes still contain the values it put there.

An earlier contract required only that the error offset be inside the
input. Changing a copy of the decoder to report the output count passed
that proof. The new checks cover that mistake, the reverse mix-up, a
position one byte too late and a wrong byte just before a final `FF`.

## Replay Command

```bash
# First build the compiler, put `rattle` on PATH, and run in rattle/:
#   bazel test --jobs=4 //tests/prover:bounded_test
bash lab/codec/printable_binary/check.sh
```
