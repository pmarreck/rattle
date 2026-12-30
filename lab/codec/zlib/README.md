# Test cases for the cost checker (`zlib_bounded`)

Upstream [rattle/examples/zlib/README.md](../../../rattle/examples/zlib/README.md) proves `#![total]` termination and functional correctness for RFC 1950/1951 zlib, while explicitly noting:

> *"The crate is marked `#![total]`, so both functions are additionally proven to terminate and to never panic. The only way for them to fail is to run out of heap or stack memory."*

This smaller implementation, `zlib_bounded`, has termination proofs for its library functions under their preconditions. They allocate no heap memory. It lacks upstream's proof that decompression is correct.

For 4 of the 13 library functions in this test program, AnTT proved that one call fits its abstract step limit in the linked intermediate code. These are the table helpers `len_base`, `len_extra_bits`, `dist_base` and `dist_extra_bits`. The other nine step limits, including those of the compressor and decompressors, still rely on the compiler to count. So do all the traffic and space limits. See [the two codec reports](../../../docs/plan_context/cost/proving_the_count.md#what-the-two-codec-reports-cover).

The checksum functions and the header check (without a preset dictionary) agree with the definitions in [specs/Lib.antt](specs/Lib.antt). **No contract of the compressor or the decompressors says which bytes come out.** `zlib_decompress_fixed` supports one final `BTYPE=01` block, with a stream length and `max_out` below 100000.

## Library Functions (`src/main.rt`)

| Function | What the contract says | `cost steps` | `cost mem_bytes` | `cost space` |
|---|---|---|---|---|
| `is_zlib_header(cmf, flg)` | Agrees with `specs.is_zlib_header` (RFC 1950 §2.2) | `64` (`O(1)`) | `0` | `128` (`O(1)`) |
| `adler32(bytes: &[u8])` | Agrees with `specs.adler32` (RFC 1950 §2.2 & §9). Test value: `"Wikipedia"` = `0x11E60398` | `48 * len + 48` | `len` (1 byte for each) | `256` (`O(1)`) |
| `crc32(bytes: &[u8])` | Agrees with `specs.crc32` (RFC 1952 / IEEE 802.3). Test value: `"123456789"` = `0xCBF43926` | `256 * len + 64` | `len` (1 byte for each) | `256` (`O(1)`) |
| `zlib_compress_stored(data, out)` | The result is the input length + 11, and the output keeps its length | `128 * len + 256` | `2 * len + 11` | `512` (`O(1)`) |
| `zlib_decompress_stored(stream, out)` | The result is at most the output length + 1, and the output keeps its length | `128 * len + 256` | `2 * len + 16` | `600` (`O(1)`) |
| `zlib_decompress_fixed(stream, out, max_out)` | The result is at most `max_out` + 1, and the output keeps its length | `18000 * max_out + 4096` (`O(max_out)`) | `560 * max_out + 32` | `1216` (`O(1)`) |

Tested natively against real `libz.so`-compressed streams (`"Wikipedia"` 9B->17B, `"Hello, Rattle! Rattle! Rattle!"` 30B->23B with `dist=8, len=15` overlapping LZ77 back-reference, `"AAAAAAAAAAAAAAAAAAAA"` 20B->11B with `dist=1, len=19` RLE back-reference) plus corrupted Adler-32 and zip-bomb (`20B -> 10B` cap) rejection controls.

## Negative Controls (`check.sh`)

Each control requires the theorem command to exit with status 1 and print all the expected diagnostic fragments. Four checks also run against a different failure log and must reject it.

1. `nc1_adler_modulus`: corrupting RFC 1950 modulus `65521 -> 65520` fails `adler32-loop-i-preserved`.
2. `nc2_crc32_poly`: corrupting RFC 1952 polynomial `0xEDB88320 -> 0xEDB88321` fails `crc32-loop-bit-preserved`.
3. `nc3_nonconst_space`: replacing `O(1)`-space loop with `O(n)` recursion under constant `cost space { 256 }` fails with AnTT counterexample `at rem = 1`.
4. `nc4_const_steps_lie`: lying with constant `cost steps { 256 }` on `O(n)` `adler32` fails with AnTT slice-length counterexample.
5. `nc5_zero_mem_bytes_lie`: lying with `cost mem_bytes { 0 }` on `adler32` fails with `cost bound violated for zlib_bounded::adler32 (cost mem_bytes)`.
6. `nc6_fixed_const_steps_lie`: lying with constant `cost steps { 1000 }` on `zlib_decompress_fixed` fails with AnTT counterexample `at max_out = 1`.
7. The compiler refuses the `128`-byte space limit in `nc7_fixed_space_lie`. It counts 1,212 bytes.

## Replay Command

```bash
# First build the compiler, put `rattle` on PATH, and run in rattle/:
#   bazel test --jobs=4 //tests/prover:bounded_test
bash lab/codec/zlib/check.sh
```
