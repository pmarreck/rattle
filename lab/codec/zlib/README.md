# Bounded Verified `zlib` Core (`lab/codec/zlib/`)

Upstream [rattle/examples/zlib/README.md](../../../rattle/examples/zlib/README.md) proves `#![total]` termination and functional correctness for RFC 1950/1951 zlib, while explicitly noting:

> *"The crate is marked `#![total]`, so both functions are additionally proven to terminate and to never panic. The only way for them to fail is to run out of heap or stack memory."*

This crate (`zlib_bounded`) closes that gap for the RFC 1950 / 1951 / 1952 streaming checksum and stored-block layer by proving **`#![total]` AND `#![bounded]` simultaneously** on every library function — with **zero heap allocation**, **proved `O(1)` constant stack space**, **exact `O(n)` CPU steps**, and **exact `O(n)` memory traffic**:

## Verified Library Functions (`src/main.rt`)

| Function | Functional Proof (AnTT) | `cost steps` | `cost mem_bytes` | `cost space` |
|---|---|---|---|---|
| `is_zlib_header(cmf, flg)` | RFC 1950 §2.2 header spec (`specs.is_zlib_header`) | `64` (`O(1)`) | `0` | `128` (`O(1)`) |
| `adler32(bytes: &[u8])` | RFC 1950 §2.2 & §9 Adler-32 fold (`specs.adler32`), golden `"Wikipedia"` = `0x11E60398` | `48 * len + 48` | `len` (exact 1 B/B) | `256` (`O(1)`) |
| `crc32(bytes: &[u8])` | RFC 1952 / IEEE 802.3 nested `O(n*8)` bitwise fold (`specs.crc32`), golden `"123456789"` = `0xCBF43926` | `256 * len + 64` | `len` (exact 1 B/B) | `256` (`O(1)`) |
| `zlib_compress_stored(data, out)` | Fused single-pass RFC 1950/1951 stored-block encoder (`result ≡ len + 11`, `out_len_kept`) | `128 * len + 256` | `2 * len + 11` | `512` (`O(1)`) |
| `zlib_decompress_stored(stream, out)` | Fused single-pass RFC 1950/1951 stored-block decoder + header/NLEN/Adler-32 validation | `128 * len + 256` | `2 * len + 16` | `600` (`O(1)`) |
| `zlib_decompress_fixed(stream, out, max_out)` | **RFC 1951 §3.2.5/§3.2.6 Fixed-Huffman + LZ77 overlapping back-reference decompressor** (`BTYPE=01`, 7 `O(1)` bit/table helpers, fused Adler-32, **compile-time zip-bomb immunity**) | `18000 * max_out + 4096` (`O(max_out)`) | `560 * max_out + 32` | `1216` (`O(1)`) |

Tested natively against real `libz.so`-compressed streams (`"Wikipedia"` 9B->17B, `"Hello, Rattle! Rattle! Rattle!"` 30B->23B with `dist=8, len=15` overlapping LZ77 back-reference, `"AAAAAAAAAAAAAAAAAAAA"` 20B->11B with `dist=1, len=19` RLE back-reference) plus corrupted Adler-32 and zip-bomb (`20B -> 10B` cap) rejection controls.

## MFIC Negative Controls (`check.sh`)

1. `nc1_adler_modulus`: corrupting RFC 1950 modulus `65521 -> 65520` fails `adler32-loop-i-preserved`.
2. `nc2_crc32_poly`: corrupting RFC 1952 polynomial `0xEDB88320 -> 0xEDB88321` fails `crc32-loop-bit-preserved`.
3. `nc3_nonconst_space`: replacing `O(1)`-space loop with `O(n)` recursion under constant `cost space { 256 }` fails with AnTT counterexample `at rem = 1`.
4. `nc4_const_steps_lie`: lying with constant `cost steps { 256 }` on `O(n)` `adler32` fails with AnTT slice-length counterexample.
5. `nc5_zero_mem_bytes_lie`: lying with `cost mem_bytes { 0 }` on `adler32` fails with `cost bound violated for zlib_bounded::adler32 (cost mem_bytes)`.
6. `nc6_fixed_const_steps_lie`: lying with constant `cost steps { 1000 }` on `zlib_decompress_fixed` fails with AnTT counterexample `at max_out = 1`.
7. `nc7_fixed_space_lie`: lying with undersized `cost space { 128 }` on `zlib_decompress_fixed` fails with AnTT frame-space counterexample.

## Replay Command

```bash
bash lab/codec/zlib/check.sh
```
