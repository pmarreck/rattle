# AnTT Translation Validator (`lab/validator/`)

Stages 1–3 (ARM64 Linux scalar, NEON SIMD, and Darwin Mach-O 64-bit Apple M4 Max `FEAT_SME2`) verified translation validator connecting **exact serialized `MirFile` binary bytes** to **exact linked AArch64 ELF64 & Darwin Mach-O 64-bit executable bytes** directly inside AnTT — leaving `arm64-emit`, `llvm-mc`, and `ld.lld` completely untrusted.

## Modules

- [Reader.antt](src/Reader.antt): fail-closed little-endian binary combinators.
- [Elf64.antt](src/Elf64.antt): complete ELF64 AArch64 binary parser verifying magic, 64-bit LE, `ET_EXEC`, `EM_AARCH64 (183)`, `PT_LOAD` bounds, non-executable `PT_GNU_STACK`, and aligned `e_entry`.
- [MachO64.antt](src/MachO64.antt): complete Mach-O 64-bit AArch64 binary parser verifying `MH_MAGIC_64`, `CPU_TYPE_ARM64`, all `LC_SEGMENT_64` load commands and section bounds, and extracting the unique `__TEXT,__text` section.
- [A64Decode.antt](src/A64Decode.antt): fail-closed 32-bit AArch64 + 128-bit AdvSIMD (NEON) + Apple M4 Max `FEAT_SME2` Streaming-SVE instruction decoder enforcing zero `x18`, zero unknown opcodes, zero indirect branches, and closed-world branch-target closure inside `.text`.
- [A64Exec.antt](src/A64Exec.antt): flat-byte-memory operational semantics (`ByteMem`) with explicit bounds checks, real 128-bit NEON vector registers `v0`/`v1`, real SME2 Streaming-SVE vector registers `z0`/`z1`, predicate `p0`, and `PSTATE.SM` (`smstart`/`smstop` discipline), `insts_retired`, split `buffer_bytes` vs. `frame_bytes`, exact dynamic stack depth (`init_sp - min_sp`), and decoded basic-block cost aggregation.
- [MirDecode.antt](src/MirDecode.antt): fail-closed binary decoder for serialized `MirFile` bytes directly into upstream `RattleLanguage.Syntax` (`CrateCode`, `Function`, `Statement`, `Body`, `Rvalue`, `Place`, `Ty`).
- [Check.antt](src/Check.antt): `Artifact`, `CutPoint`, `CostClaim`, executable `validate : Artifact → Bool`, and soundness theorem `validate_sound : validate a ≡ true → ValidatedArtifact a`.
- [Witness.antt](src/Witness.antt): real 1,720-byte linked `buf_xor.elf` (178 instructions) + 642-byte serialized MIR app crate, exact block-visit cost bridge (`2156` insts, `49` buffer bytes, `10560` frame bytes, `496` stack bytes, exit `20`), plus guarded 8-key runtime check.
- [WitnessSlice.antt](src/WitnessSlice.antt): nonuniform vertical-slice witness (`fixtures/slice_vertical.rt`: nonzero start `1`, prime length `19` in `21`B buffer, two compositional bytewise passes, 4 guard bytes, zero-trip & short-length loops, 12 bounds checks eliminated, 2,336-byte linked ELF64, 332 instructions, exit `183`).
- [WitnessNeon.antt](src/WitnessNeon.antt): real 1,616-byte linked `simd_neon.elf` (`simd_nonzero_start.rt`, 160 instructions: 64B NEON fill + nonzero-start 3×16 NEON XOR + 15B scalar tail, 6 bounds checks eliminated, exit `73`, `<=285` insts, `196` buffer bytes, `<=544` stack bytes), plus guarded 8-key runtime check.
- [WitnessSme2.antt](src/WitnessSme2.antt): real 1,824-byte Darwin Mach-O 64-bit `simd_sme2.o` (233 instructions) validated across ALL THREE hardware capability profiles on the SAME binary — Apple M4 Max `FEAT_SME2` (`svl = 64`, `<=182` insts, exact `194`B traffic, `<=624`B stack), short-SVL fallback (`svl = 32` -> NEON, `<=302` insts, exact `194`B traffic), and non-SME2 NEON (`cap = 0`, `<=302` insts) — plus bit-identical 8-key nonuniform runtime checks across all 3 profiles (24 runs).

## Running

```bash
# Offline Nix CI check (172/172 AnTT decls + 26 binary-level negative controls)
nix build --no-link -L .#checks.x86_64-linux.validator

# Live byte-for-byte hash verification against freshly compiled MIR + ELF64 + Mach-O 64
bash lab/validator/verify-bytes.sh
```
