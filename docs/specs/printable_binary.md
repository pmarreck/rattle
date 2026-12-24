# PrintableBinary — Standalone Cleanroom Specification (v1)

## 1. Purpose

**PrintableBinary** is a deterministic, bijective byte-to-UTF-8 text codec. It represents arbitrary binary data (`&[u8]`) as visible UTF-8 text without emitting terminal control sequences. It does not survive Unicode normalization: NFC changes the glyph for `;` (U+037E) to `;` itself. It keeps the 66 common identifier/path ASCII bytes (`A–Z`, `a–z`, `0–9`, `.`, `@`, `^`, `_`) mapped to themselves so embedded ASCII remains immediately readable.

This standalone specification is self-contained: an implementer should be able to build, test, and formally verify a byte-for-byte compatible PrintableBinary library in Rattle from this document alone.

## 2. Bytewise Mapping Properties

- **Domain**: every byte value `b ∈ 0..=255` (`u8`).
- **Codomain**: 256 **pairwise-distinct**, non-empty, valid UTF-8 scalar encodings of length `1`, `2`, or `3` bytes (`max_glyph_bytes = 3`).
- **Identity passthrough set (66 bytes)**:
  - `0x2E` (`.`)
  - `0x30..=0x39` (`0`–`9`)
  - `0x40` (`@`)
  - `0x41..=0x5A` (`A`–`Z`)
  - `0x5E` (`^`), `0x5F` (`_`)
  - `0x61..=0x7A` (`a`–`z`)
- **Prefix-free UTF-8 property**: because every glyph is a single Unicode scalar value encoded in canonical UTF-8, the 256 encoded byte sequences are prefix-free and uniquely decodable left-to-right in a single linear pass with zero lookahead beyond the UTF-8 lead byte's length (`1`, `2`, or `3` bytes).

## 3. Core API Contract

An implementation should provide at minimum the following pure core operations (caller-supplied buffers, zero ambient I/O):

### 3.1 Single-Byte Bijection

- `encode_byte(b: u8) -> (u8, u8, u8, u8)` (or a fixed `[u8; 3]` + `len: u8` in `1..=3`):
  - Returns the exact canonical UTF-8 byte sequence from Section 6 for byte `b`.
- `decode_glyph(input: &[u8]) -> Option<(u8, usize)>`:
  - Inspects the UTF-8 scalar at `input[0..]`.
  - If the prefix matches one of the 256 canonical glyph sequences of length `k ∈ 1..=3` (with `k <= input.len()`), returns `Some((byte, k))`.
  - Otherwise returns `None`.
- **Bijection theorem (required proof target)**:
  - For every `b: u8`, decoding the encoded bytes of `b` returns `Some((b, len))`.
  - Distinct bytes `b1 != b2` map to distinct glyph byte sequences.

### 3.2 Slice Encoding & Decoding

- `encode_slice(input: &[u8], out: &mut [u8]) -> usize`:
  - **Precondition**: `out.len() >= 3 * input.len()`.
  - Encodes each `input[i]` sequentially into `out`, returning total bytes written `n <= 3 * input.len()`.
  - **Complexity**: `O(input.len())` time, `O(input.len())` bytes written, `O(1)` transient scratch space.
- `decode_slice(input: &[u8], out: &mut [u8]) -> Result<usize, DecodeError>` (strict mode) and/or recovery mode:
  - **Precondition**: `out.len() >= input.len()` (since every glyph is `1..=3` bytes -> `1` byte, decoding never expands length).
  - **Strict mode**: advances by `k` for each valid glyph and writes `b` to `out`; returns `Err(InvalidAt(offset))` on any unmapped or truncated UTF-8 sequence.
  - **Recovery mode (optional)**: passes unmapped single bytes through verbatim while counting invalid runs.
  - **Round-trip theorem (required proof target)**: for every `input: &[u8]` and sufficiently large buffers, `decode_slice(&encoded[..n], &mut back) == Ok(input.len())` and `back[..input.len()] == input`.

### 3.3 Optional Preservation Flags & Integrity Checksum

- **Preservation modes (optional)**:
  - `preserve_space`: byte `0x20` encodes as ASCII `0x20` (`' '`) instead of `␣` (`E2 90 A3`), and `0x20` decodes to `0x20`.
  - `preserve_tab`: byte `0x09` encodes as `0x09` instead of `⇥` (`E2 87 A5`).
  - `preserve_crlf`: bytes `0x0A`/`0x0D` pass through verbatim instead of `¶`/`⏎`.
- **CRC-32/ISO-HDLC (optional container checksum)**:
  - Reflected polynomial `0xEDB88320`, init `0xFFFFFFFF`, final XOR `0xFFFFFFFF`.
  - Pinned test vector: `crc32(b"123456789") == 0xCBF43926`.

## 4. Reference Test Vectors

| Input bytes (hex) | Expected UTF-8 output (hex) | Visible text |
| --- | --- | --- |
| *(empty)* | *(empty)* | *(empty)* |
| `48 65 6C 6C 6F` | `48 65 6C 6C 6F` | `Hello` |
| `00` | `C2 B7` | `·` |
| `20` | `E2 90 A3` | `␣` |
| `23` | `E2 99 AF` | `♯` |
| `00 20 41 7F FE FF` | `C2 B7 E2 90 A3 41 E2 8C A6 C5 BC C5 BB` | `·␣A⌦żŻ` |

## 5. Rattle Verification & Dogfooding Goals

When implementing this specification in Rattle:

1. Use `#[never_panics]` and `#![total]` where practical.
2. Prove the single-byte round-trip / bijection and bounded-buffer safety via Rattle contracts (`requires` / `ensures`) and AnTT proofs.
3. Exercise crate-level `#![bounded]` and function-level `cost { steps, mem_bytes, space }` on leaf/helper functions (and note any friction when applying `#![bounded]` to loops or tables).
4. Record a candid UX & ergonomics report covering: what worked smoothly, any confusing compiler/prover error messages, missing stdlib/syntax conveniences, and concrete improvements for human and LLM Rattle authors.

## 6. Canonical 256-Byte Mapping Table

| Hex | Dec | Glyph | Codepoint | UTF-8 Bytes (Hex) | Len |
| --- | ---: | --- | --- | --- | ---: |
| 0x00 | 0 | `·` | U+00B7 | `C2 B7` | 2 |
| 0x01 | 1 | `¯` | U+00AF | `C2 AF` | 2 |
| 0x02 | 2 | `«` | U+00AB | `C2 AB` | 2 |
| 0x03 | 3 | `»` | U+00BB | `C2 BB` | 2 |
| 0x04 | 4 | `ϟ` | U+03DF | `CF 9F` | 2 |
| 0x05 | 5 | `¿` | U+00BF | `C2 BF` | 2 |
| 0x06 | 6 | `¡` | U+00A1 | `C2 A1` | 2 |
| 0x07 | 7 | `ª` | U+00AA | `C2 AA` | 2 |
| 0x08 | 8 | `⌫` | U+232B | `E2 8C AB` | 3 |
| 0x09 | 9 | `⇥` | U+21E5 | `E2 87 A5` | 3 |
| 0x0A | 10 | `¶` | U+00B6 | `C2 B6` | 2 |
| 0x0B | 11 | `↧` | U+21A7 | `E2 86 A7` | 3 |
| 0x0C | 12 | `§` | U+00A7 | `C2 A7` | 2 |
| 0x0D | 13 | `⏎` | U+23CE | `E2 8F 8E` | 3 |
| 0x0E | 14 | `ȯ` | U+022F | `C8 AF` | 2 |
| 0x0F | 15 | `ʘ` | U+0298 | `CA 98` | 2 |
| 0x10 | 16 | `Ɣ` | U+0194 | `C6 94` | 2 |
| 0x11 | 17 | `¹` | U+00B9 | `C2 B9` | 2 |
| 0x12 | 18 | `²` | U+00B2 | `C2 B2` | 2 |
| 0x13 | 19 | `º` | U+00BA | `C2 BA` | 2 |
| 0x14 | 20 | `³` | U+00B3 | `C2 B3` | 2 |
| 0x15 | 21 | `µ` | U+00B5 | `C2 B5` | 2 |
| 0x16 | 22 | `ɨ` | U+0268 | `C9 A8` | 2 |
| 0x17 | 23 | `⏹` | U+23F9 | `E2 8F B9` | 3 |
| 0x18 | 24 | `©` | U+00A9 | `C2 A9` | 2 |
| 0x19 | 25 | `¦` | U+00A6 | `C2 A6` | 2 |
| 0x1A | 26 | `Ƶ` | U+01B5 | `C6 B5` | 2 |
| 0x1B | 27 | `⎋` | U+238B | `E2 8E 8B` | 3 |
| 0x1C | 28 | `Ξ` | U+039E | `CE 9E` | 2 |
| 0x1D | 29 | `ǁ` | U+01C1 | `C7 81` | 2 |
| 0x1E | 30 | `ǀ` | U+01C0 | `C7 80` | 2 |
| 0x1F | 31 | `¬` | U+00AC | `C2 AC` | 2 |
| 0x20 | 32 | `␣` | U+2423 | `E2 90 A3` | 3 |
| 0x21 | 33 | `ǃ` | U+01C3 | `C7 83` | 2 |
| 0x22 | 34 | `ˮ` | U+02EE | `CB AE` | 2 |
| 0x23 | 35 | `♯` | U+266F | `E2 99 AF` | 3 |
| 0x24 | 36 | `Ꞩ` | U+A7A8 | `EA 9E A8` | 3 |
| 0x25 | 37 | `‰` | U+2030 | `E2 80 B0` | 3 |
| 0x26 | 38 | `⅋` | U+214B | `E2 85 8B` | 3 |
| 0x27 | 39 | `ʼ` | U+02BC | `CA BC` | 2 |
| 0x28 | 40 | `❨` | U+2768 | `E2 9D A8` | 3 |
| 0x29 | 41 | `❩` | U+2769 | `E2 9D A9` | 3 |
| 0x2A | 42 | `⁎` | U+204E | `E2 81 8E` | 3 |
| 0x2B | 43 | `⨦` | U+2A26 | `E2 A8 A6` | 3 |
| 0x2C | 44 | `٫` | U+066B | `D9 AB` | 2 |
| 0x2D | 45 | `˗` | U+02D7 | `CB 97` | 2 |
| 0x2E | 46 | `.` | U+002E | `2E` | 1 |
| 0x2F | 47 | `⁄` | U+2044 | `E2 81 84` | 3 |
| 0x30 | 48 | `0` | U+0030 | `30` | 1 |
| 0x31 | 49 | `1` | U+0031 | `31` | 1 |
| 0x32 | 50 | `2` | U+0032 | `32` | 1 |
| 0x33 | 51 | `3` | U+0033 | `33` | 1 |
| 0x34 | 52 | `4` | U+0034 | `34` | 1 |
| 0x35 | 53 | `5` | U+0035 | `35` | 1 |
| 0x36 | 54 | `6` | U+0036 | `36` | 1 |
| 0x37 | 55 | `7` | U+0037 | `37` | 1 |
| 0x38 | 56 | `8` | U+0038 | `38` | 1 |
| 0x39 | 57 | `9` | U+0039 | `39` | 1 |
| 0x3A | 58 | `꞉` | U+A789 | `EA 9E 89` | 3 |
| 0x3B | 59 | `;` | U+037E | `CD BE` | 2 |
| 0x3C | 60 | `˂` | U+02C2 | `CB 82` | 2 |
| 0x3D | 61 | `꞊` | U+A78A | `EA 9E 8A` | 3 |
| 0x3E | 62 | `˃` | U+02C3 | `CB 83` | 2 |
| 0x3F | 63 | `Ɂ` | U+0241 | `C9 81` | 2 |
| 0x40 | 64 | `@` | U+0040 | `40` | 1 |
| 0x41 | 65 | `A` | U+0041 | `41` | 1 |
| 0x42 | 66 | `B` | U+0042 | `42` | 1 |
| 0x43 | 67 | `C` | U+0043 | `43` | 1 |
| 0x44 | 68 | `D` | U+0044 | `44` | 1 |
| 0x45 | 69 | `E` | U+0045 | `45` | 1 |
| 0x46 | 70 | `F` | U+0046 | `46` | 1 |
| 0x47 | 71 | `G` | U+0047 | `47` | 1 |
| 0x48 | 72 | `H` | U+0048 | `48` | 1 |
| 0x49 | 73 | `I` | U+0049 | `49` | 1 |
| 0x4A | 74 | `J` | U+004A | `4A` | 1 |
| 0x4B | 75 | `K` | U+004B | `4B` | 1 |
| 0x4C | 76 | `L` | U+004C | `4C` | 1 |
| 0x4D | 77 | `M` | U+004D | `4D` | 1 |
| 0x4E | 78 | `N` | U+004E | `4E` | 1 |
| 0x4F | 79 | `O` | U+004F | `4F` | 1 |
| 0x50 | 80 | `P` | U+0050 | `50` | 1 |
| 0x51 | 81 | `Q` | U+0051 | `51` | 1 |
| 0x52 | 82 | `R` | U+0052 | `52` | 1 |
| 0x53 | 83 | `S` | U+0053 | `53` | 1 |
| 0x54 | 84 | `T` | U+0054 | `54` | 1 |
| 0x55 | 85 | `U` | U+0055 | `55` | 1 |
| 0x56 | 86 | `V` | U+0056 | `56` | 1 |
| 0x57 | 87 | `W` | U+0057 | `57` | 1 |
| 0x58 | 88 | `X` | U+0058 | `58` | 1 |
| 0x59 | 89 | `Y` | U+0059 | `59` | 1 |
| 0x5A | 90 | `Z` | U+005A | `5A` | 1 |
| 0x5B | 91 | `⟦` | U+27E6 | `E2 9F A6` | 3 |
| 0x5C | 92 | `⧷` | U+29F7 | `E2 A7 B7` | 3 |
| 0x5D | 93 | `⟧` | U+27E7 | `E2 9F A7` | 3 |
| 0x5E | 94 | `^` | U+005E | `5E` | 1 |
| 0x5F | 95 | `_` | U+005F | `5F` | 1 |
| 0x60 | 96 | `ˋ` | U+02CB | `CB 8B` | 2 |
| 0x61 | 97 | `a` | U+0061 | `61` | 1 |
| 0x62 | 98 | `b` | U+0062 | `62` | 1 |
| 0x63 | 99 | `c` | U+0063 | `63` | 1 |
| 0x64 | 100 | `d` | U+0064 | `64` | 1 |
| 0x65 | 101 | `e` | U+0065 | `65` | 1 |
| 0x66 | 102 | `f` | U+0066 | `66` | 1 |
| 0x67 | 103 | `g` | U+0067 | `67` | 1 |
| 0x68 | 104 | `h` | U+0068 | `68` | 1 |
| 0x69 | 105 | `i` | U+0069 | `69` | 1 |
| 0x6A | 106 | `j` | U+006A | `6A` | 1 |
| 0x6B | 107 | `k` | U+006B | `6B` | 1 |
| 0x6C | 108 | `l` | U+006C | `6C` | 1 |
| 0x6D | 109 | `m` | U+006D | `6D` | 1 |
| 0x6E | 110 | `n` | U+006E | `6E` | 1 |
| 0x6F | 111 | `o` | U+006F | `6F` | 1 |
| 0x70 | 112 | `p` | U+0070 | `70` | 1 |
| 0x71 | 113 | `q` | U+0071 | `71` | 1 |
| 0x72 | 114 | `r` | U+0072 | `72` | 1 |
| 0x73 | 115 | `s` | U+0073 | `73` | 1 |
| 0x74 | 116 | `t` | U+0074 | `74` | 1 |
| 0x75 | 117 | `u` | U+0075 | `75` | 1 |
| 0x76 | 118 | `v` | U+0076 | `76` | 1 |
| 0x77 | 119 | `w` | U+0077 | `77` | 1 |
| 0x78 | 120 | `x` | U+0078 | `78` | 1 |
| 0x79 | 121 | `y` | U+0079 | `79` | 1 |
| 0x7A | 122 | `z` | U+007A | `7A` | 1 |
| 0x7B | 123 | `❴` | U+2774 | `E2 9D B4` | 3 |
| 0x7C | 124 | `∣` | U+2223 | `E2 88 A3` | 3 |
| 0x7D | 125 | `❵` | U+2775 | `E2 9D B5` | 3 |
| 0x7E | 126 | `˜` | U+02DC | `CB 9C` | 2 |
| 0x7F | 127 | `⌦` | U+2326 | `E2 8C A6` | 3 |
| 0x80 | 128 | `ă` | U+0103 | `C4 83` | 2 |
| 0x81 | 129 | `Ă` | U+0102 | `C4 82` | 2 |
| 0x82 | 130 | `Ǎ` | U+01CD | `C7 8D` | 2 |
| 0x83 | 131 | `ǟ` | U+01DF | `C7 9F` | 2 |
| 0x84 | 132 | `Ǟ` | U+01DE | `C7 9E` | 2 |
| 0x85 | 133 | `ȧ` | U+0227 | `C8 A7` | 2 |
| 0x86 | 134 | `Ȧ` | U+0226 | `C8 A6` | 2 |
| 0x87 | 135 | `ǡ` | U+01E1 | `C7 A1` | 2 |
| 0x88 | 136 | `ƀ` | U+0180 | `C6 80` | 2 |
| 0x89 | 137 | `Ƀ` | U+0243 | `C9 83` | 2 |
| 0x8A | 138 | `Ɓ` | U+0181 | `C6 81` | 2 |
| 0x8B | 139 | `ƃ` | U+0183 | `C6 83` | 2 |
| 0x8C | 140 | `Ƃ` | U+0182 | `C6 82` | 2 |
| 0x8D | 141 | `ć` | U+0107 | `C4 87` | 2 |
| 0x8E | 142 | `Ć` | U+0106 | `C4 86` | 2 |
| 0x8F | 143 | `ĉ` | U+0109 | `C4 89` | 2 |
| 0x90 | 144 | `Ĉ` | U+0108 | `C4 88` | 2 |
| 0x91 | 145 | `č` | U+010D | `C4 8D` | 2 |
| 0x92 | 146 | `Č` | U+010C | `C4 8C` | 2 |
| 0x93 | 147 | `ċ` | U+010B | `C4 8B` | 2 |
| 0x94 | 148 | `Ċ` | U+010A | `C4 8A` | 2 |
| 0x95 | 149 | `ď` | U+010F | `C4 8F` | 2 |
| 0x96 | 150 | `Ď` | U+010E | `C4 8E` | 2 |
| 0x97 | 151 | `Đ` | U+0110 | `C4 90` | 2 |
| 0x98 | 152 | `ȸ` | U+0238 | `C8 B8` | 2 |
| 0x99 | 153 | `Ɗ` | U+018A | `C6 8A` | 2 |
| 0x9A | 154 | `ƌ` | U+018C | `C6 8C` | 2 |
| 0x9B | 155 | `Ƌ` | U+018B | `C6 8B` | 2 |
| 0x9C | 156 | `ȡ` | U+0221 | `C8 A1` | 2 |
| 0x9D | 157 | `ĕ` | U+0115 | `C4 95` | 2 |
| 0x9E | 158 | `Ĕ` | U+0114 | `C4 94` | 2 |
| 0x9F | 159 | `Ě` | U+011A | `C4 9A` | 2 |
| 0xA0 | 160 | `ė` | U+0117 | `C4 97` | 2 |
| 0xA1 | 161 | `ȩ` | U+0229 | `C8 A9` | 2 |
| 0xA2 | 162 | `Ȩ` | U+0228 | `C8 A8` | 2 |
| 0xA3 | 163 | `ƒ` | U+0192 | `C6 92` | 2 |
| 0xA4 | 164 | `Ƒ` | U+0191 | `C6 91` | 2 |
| 0xA5 | 165 | `ǵ` | U+01F5 | `C7 B5` | 2 |
| 0xA6 | 166 | `Ǵ` | U+01F4 | `C7 B4` | 2 |
| 0xA7 | 167 | `ğ` | U+011F | `C4 9F` | 2 |
| 0xA8 | 168 | `Ğ` | U+011E | `C4 9E` | 2 |
| 0xA9 | 169 | `ǧ` | U+01E7 | `C7 A7` | 2 |
| 0xAA | 170 | `Ǧ` | U+01E6 | `C7 A6` | 2 |
| 0xAB | 171 | `ḡ` | U+1E21 | `E1 B8 A1` | 3 |
| 0xAC | 172 | `Ḡ` | U+1E20 | `E1 B8 A0` | 3 |
| 0xAD | 173 | `ĥ` | U+0125 | `C4 A5` | 2 |
| 0xAE | 174 | `Ĥ` | U+0124 | `C4 A4` | 2 |
| 0xAF | 175 | `ȟ` | U+021F | `C8 9F` | 2 |
| 0xB0 | 176 | `Ȟ` | U+021E | `C8 9E` | 2 |
| 0xB1 | 177 | `ƕ` | U+0195 | `C6 95` | 2 |
| 0xB2 | 178 | `Ƕ` | U+01F6 | `C7 B6` | 2 |
| 0xB3 | 179 | `ĭ` | U+012D | `C4 AD` | 2 |
| 0xB4 | 180 | `Ĭ` | U+012C | `C4 AC` | 2 |
| 0xB5 | 181 | `Ǐ` | U+01CF | `C7 8F` | 2 |
| 0xB6 | 182 | `İ` | U+0130 | `C4 B0` | 2 |
| 0xB7 | 183 | `ȉ` | U+0209 | `C8 89` | 2 |
| 0xB8 | 184 | `ȋ` | U+020B | `C8 8B` | 2 |
| 0xB9 | 185 | `ĵ` | U+0135 | `C4 B5` | 2 |
| 0xBA | 186 | `Ĵ` | U+0134 | `C4 B4` | 2 |
| 0xBB | 187 | `ǰ` | U+01F0 | `C7 B0` | 2 |
| 0xBC | 188 | `ǩ` | U+01E9 | `C7 A9` | 2 |
| 0xBD | 189 | `Ǩ` | U+01E8 | `C7 A8` | 2 |
| 0xBE | 190 | `ķ` | U+0137 | `C4 B7` | 2 |
| 0xBF | 191 | `Ķ` | U+0136 | `C4 B6` | 2 |
| 0xC0 | 192 | `ƙ` | U+0199 | `C6 99` | 2 |
| 0xC1 | 193 | `Ƙ` | U+0198 | `C6 98` | 2 |
| 0xC2 | 194 | `ĺ` | U+013A | `C4 BA` | 2 |
| 0xC3 | 195 | `Ĺ` | U+0139 | `C4 B9` | 2 |
| 0xC4 | 196 | `ľ` | U+013E | `C4 BE` | 2 |
| 0xC5 | 197 | `Ľ` | U+013D | `C4 BD` | 2 |
| 0xC6 | 198 | `ƚ` | U+019A | `C6 9A` | 2 |
| 0xC7 | 199 | `Ƚ` | U+023D | `C8 BD` | 2 |
| 0xC8 | 200 | `Ń` | U+0143 | `C5 83` | 2 |
| 0xC9 | 201 | `ǹ` | U+01F9 | `C7 B9` | 2 |
| 0xCA | 202 | `Ň` | U+0147 | `C5 87` | 2 |
| 0xCB | 203 | `ņ` | U+0146 | `C5 86` | 2 |
| 0xCC | 204 | `Ņ` | U+0145 | `C5 85` | 2 |
| 0xCD | 205 | `ȵ` | U+0235 | `C8 B5` | 2 |
| 0xCE | 206 | `ŏ` | U+014F | `C5 8F` | 2 |
| 0xCF | 207 | `Ŏ` | U+014E | `C5 8E` | 2 |
| 0xD0 | 208 | `Ǒ` | U+01D1 | `C7 91` | 2 |
| 0xD1 | 209 | `ȫ` | U+022B | `C8 AB` | 2 |
| 0xD2 | 210 | `Ȫ` | U+022A | `C8 AA` | 2 |
| 0xD3 | 211 | `ȱ` | U+0231 | `C8 B1` | 2 |
| 0xD4 | 212 | `ƥ` | U+01A5 | `C6 A5` | 2 |
| 0xD5 | 213 | `Ƥ` | U+01A4 | `C6 A4` | 2 |
| 0xD6 | 214 | `ȹ` | U+0239 | `C8 B9` | 2 |
| 0xD7 | 215 | `ɋ` | U+024B | `C9 8B` | 2 |
| 0xD8 | 216 | `ŕ` | U+0155 | `C5 95` | 2 |
| 0xD9 | 217 | `Ŕ` | U+0154 | `C5 94` | 2 |
| 0xDA | 218 | `ř` | U+0159 | `C5 99` | 2 |
| 0xDB | 219 | `Ř` | U+0158 | `C5 98` | 2 |
| 0xDC | 220 | `ŗ` | U+0157 | `C5 97` | 2 |
| 0xDD | 221 | `Ŗ` | U+0156 | `C5 96` | 2 |
| 0xDE | 222 | `ś` | U+015B | `C5 9B` | 2 |
| 0xDF | 223 | `Ś` | U+015A | `C5 9A` | 2 |
| 0xE0 | 224 | `š` | U+0161 | `C5 A1` | 2 |
| 0xE1 | 225 | `Š` | U+0160 | `C5 A0` | 2 |
| 0xE2 | 226 | `ş` | U+015F | `C5 9F` | 2 |
| 0xE3 | 227 | `Ş` | U+015E | `C5 9E` | 2 |
| 0xE4 | 228 | `ť` | U+0165 | `C5 A5` | 2 |
| 0xE5 | 229 | `Ť` | U+0164 | `C5 A4` | 2 |
| 0xE6 | 230 | `ţ` | U+0163 | `C5 A3` | 2 |
| 0xE7 | 231 | `Ţ` | U+0162 | `C5 A2` | 2 |
| 0xE8 | 232 | `ț` | U+021B | `C8 9B` | 2 |
| 0xE9 | 233 | `Ț` | U+021A | `C8 9A` | 2 |
| 0xEA | 234 | `ŭ` | U+016D | `C5 AD` | 2 |
| 0xEB | 235 | `Ŭ` | U+016C | `C5 AC` | 2 |
| 0xEC | 236 | `Ǔ` | U+01D3 | `C7 93` | 2 |
| 0xED | 237 | `ű` | U+0171 | `C5 B1` | 2 |
| 0xEE | 238 | `ȕ` | U+0215 | `C8 95` | 2 |
| 0xEF | 239 | `Ʉ` | U+0244 | `C9 84` | 2 |
| 0xF0 | 240 | `Ṿ` | U+1E7E | `E1 B9 BE` | 3 |
| 0xF1 | 241 | `Ʋ` | U+01B2 | `C6 B2` | 2 |
| 0xF2 | 242 | `ŵ` | U+0175 | `C5 B5` | 2 |
| 0xF3 | 243 | `Ŵ` | U+0174 | `C5 B4` | 2 |
| 0xF4 | 244 | `ŷ` | U+0177 | `C5 B7` | 2 |
| 0xF5 | 245 | `Ŷ` | U+0176 | `C5 B6` | 2 |
| 0xF6 | 246 | `Ÿ` | U+0178 | `C5 B8` | 2 |
| 0xF7 | 247 | `ȳ` | U+0233 | `C8 B3` | 2 |
| 0xF8 | 248 | `ƴ` | U+01B4 | `C6 B4` | 2 |
| 0xF9 | 249 | `Ƴ` | U+01B3 | `C6 B3` | 2 |
| 0xFA | 250 | `ź` | U+017A | `C5 BA` | 2 |
| 0xFB | 251 | `Ź` | U+0179 | `C5 B9` | 2 |
| 0xFC | 252 | `ž` | U+017E | `C5 BE` | 2 |
| 0xFD | 253 | `Ž` | U+017D | `C5 BD` | 2 |
| 0xFE | 254 | `ż` | U+017C | `C5 BC` | 2 |
| 0xFF | 255 | `Ż` | U+017B | `C5 BB` | 2 |
