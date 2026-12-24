# Per-Instruction Hardware Silicon Micro-Oracle (`lab/backend/isa-oracle/`)

Hardware-qualification oracle (strictly outside pure Nix CI, since execution requires physical AMD/Intel AVX2 and Apple Silicon M4 Max `FEAT_SME2` CPUs) that runs a hand-picked subset of the encodings used by the decoders ([X64Decode.antt](../../validator/src/X64Decode.antt), [A64Decode.antt](../../validator/src/A64Decode.antt)) and by [Simd.antt](../arm64/proofs/src/Simd.antt) on real hardware, and compares the results with expectations written in C. It does not read or run the AnTT models.

## What It Checks

- **`run_x64.sh` (`x64_oracle.c`)**: Executes raw `.byte` AVX2 (`vmovd`, `vpbroadcastb`, `vmovdqu` load/store, `vpxor`, `vpand`, `vpor`, `vpaddb`, `vzeroupper`) and scalar byte-XOR encodings on physical x86-64 silicon across 6 nonuniform edge-case keys (`0x00, 0x01, 0x31, 0x7f, 0x80, 0xff`) at misaligned offset 17 surrounded by `0xA5`/`0x5A` guard bytes, plus a valid-instruction `vpxor -> vpor` negative control.
- **`run_m4max.sh` (`arm64_oracle.c`)**: Executes all 28 raw `.inst` 32-bit NEON (`dup`, `ldr q0`, `eor/and/orr/add v0.16b`, `str q0/q1`) and Apple M4 Max `FEAT_SME2` Streaming-SVE (`rdsvl`, `stp/ldp d8..d15`, `smstart/smstop sm`, `dup z1.b`, `whilelo p0.b` with both partial 17-byte and nonzero-start 63-byte predicates, `ld1b`, `eor/and/orr/add z0`, `st1b`) encodings on physical Apple M4 Max silicon, plus valid-32-bit `eor -> orr` negative controls on both SME2 and NEON.

## Running

```bash
# Physical x86-64 (AVX2) host:
bash lab/backend/isa-oracle/run_x64.sh

# Physical Apple M4 Max (local on macOS or over SSH to `m4max`):
bash lab/backend/isa-oracle/run_m4max.sh m4max
```
