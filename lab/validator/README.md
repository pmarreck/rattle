# AnTT Translation Validator (`lab/validator/`)

Stages 1–4 (ARM64 Linux scalar, ARM64 NEON SIMD, Darwin Mach-O 64-bit Apple M4 Max `FEAT_SME2`, and x86-64 Linux 256-bit AVX2) verified translation validator connecting **exact serialized `MirFile` binary bytes** to **exact linked x86-64 ELF64, AArch64 ELF64, and Darwin Mach-O 64-bit executable bytes** directly inside AnTT — leaving `x86_64-emit`, `arm64-emit`, `llvm-mc`, and `ld.lld` completely untrusted.

## Modules

- [Reader.antt](src/Reader.antt): fail-closed little-endian binary combinators.
- [Elf64.antt](src/Elf64.antt): complete ELF64 AArch64 (`EM_AARCH64=183`) & x86-64 (`EM_X86_64=62`) binary parser verifying magic, 64-bit LE, `ET_EXEC`, `PT_LOAD` bounds, non-executable `PT_GNU_STACK`, and entry bounds.
- [MachO64.antt](src/MachO64.antt): complete Mach-O 64-bit AArch64 binary parser verifying `MH_MAGIC_64`, `CPU_TYPE_ARM64`, all `LC_SEGMENT_64` load commands and section bounds, and extracting the unique `__TEXT,__text` section.
- [A64Decode.antt](src/A64Decode.antt) & [A64Exec.antt](src/A64Exec.antt): fail-closed 32-bit AArch64 + 128-bit NEON + Apple M4 Max `FEAT_SME2` Streaming-SVE decoder & operational semantics (`v0`/`v1`, `z0`/`z1`, `p0`, `PSTATE.SM`, flat `ByteMem`).
- [X64Decode.antt](src/X64Decode.antt) & [X64Exec.antt](src/X64Exec.antt): fail-closed variable-length x86-64 + 256-bit AVX2 decoder (enforcing closed-world instruction-boundary branch targets) & operational semantics (`ymm0`/`ymm1`, `avx_dirty`/`vzeroupper`, `cpuid`+`xgetbv`, flat `ByteMem`).
- [MirDecode.antt](src/MirDecode.antt): fail-closed binary decoder for serialized `MirFile` bytes directly into upstream `RattleLanguage.Syntax`.
- [Check.antt](src/Check.antt): `Artifact`, `CutPoint`, `CostClaim`, executable `validate : Artifact → Bool`, and soundness theorem `validate_sound : validate a ≡ true → ValidatedArtifact a`.
- [Witness.antt](src/Witness.antt), [WitnessSlice.antt](src/WitnessSlice.antt), [WitnessNeon.antt](src/WitnessNeon.antt), [WitnessSme2.antt](src/WitnessSme2.antt), [WitnessX64.antt](src/WitnessX64.antt): 5 real compiled binaries (1,720B `buf_xor.elf`, 2,336B `slice_vertical.elf`, 1,616B `simd_neon.elf`, 1,824B Darwin Mach-O `simd_sme2.o`, 1,952B `simd_x64.elf`), culminating in `six_profile_cross_arch_binary_equivalence` proving bit-identical execution across all **6 hardware profiles** (x86-64 AVX2, x86-64 Scalar, ARM64 Linux NEON, Darwin Apple M4 Max `FEAT_SME2`, Darwin Short-SVL fallback, Darwin NEON)!

## Running

```bash
# Offline Nix CI check (217/217 AnTT decls + 32 binary-level negative controls)
nix build --no-link -L .#checks.x86_64-linux.validator

# Live byte-for-byte hash verification against freshly compiled MIR + ELF64 + Mach-O 64 (all 5 binaries)
bash lab/validator/verify-bytes.sh
```
