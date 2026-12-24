# Binary Checker (`lab/validator/`)

Stages 1–4 (ARM64 Linux scalar, ARM64 NEON SIMD, Darwin Mach-O 64-bit Apple M4 Max `FEAT_SME2`, and x86-64 Linux 256-bit AVX2) decode serialized `MirFile` bytes and linked x86-64 ELF64, AArch64 ELF64 and Darwin Mach-O bytes inside AnTT, then execute the machine code in an instruction model on fixed inputs.

The decoded MIR is not used after it is parsed. The expected exit codes and buffers are written by hand, and the MIR of another program passes too. A version that runs the MIR by Rattle's own machine semantics and holds each binary to it is in testing.

This is not yet translation validation. It covers the inputs we chose and no others, so `x86_64-emit`, `arm64-emit`, `llvm-mc` and `ld.lld` are still trusted. See the [audit](../../docs/plan_context/audit/round2.md) for the known gaps.

## Modules

- [Reader.antt](src/Reader.antt): fail-closed little-endian binary combinators.
- [Elf64.antt](src/Elf64.antt): subset parser for ELF64 on AArch64 (`EM_AARCH64=183`) and x86-64 (`EM_X86_64=62`), checking magic, 64-bit LE, `ET_EXEC`, `PT_LOAD` bounds, non-executable `PT_GNU_STACK`, and entry bounds.
- [MachO64.antt](src/MachO64.antt): subset parser for 64-bit AArch64 Mach-O, checking `MH_MAGIC_64`, `CPU_TYPE_ARM64`, all `LC_SEGMENT_64` load commands and section bounds, and extracting the unique `__TEXT,__text` section.
- [A64Decode.antt](src/A64Decode.antt) & [A64Exec.antt](src/A64Exec.antt): fail-closed 32-bit AArch64 + 128-bit NEON + Apple M4 Max `FEAT_SME2` Streaming-SVE decoder & operational semantics (`v0`/`v1`, `z0`/`z1`, `p0`, `PSTATE.SM`, flat `ByteMem`).
- [X64Decode.antt](src/X64Decode.antt) & [X64Exec.antt](src/X64Exec.antt): fail-closed variable-length x86-64 + 256-bit AVX2 decoder (enforcing closed-world instruction-boundary branch targets) & operational semantics (`ymm0`/`ymm1`, `avx_dirty`/`vzeroupper`, `cpuid`+`xgetbv`, flat `ByteMem`). The x86-64 model is known to differ from hardware: it does not sign-extend 8-bit immediates.
- [MirDecode.antt](src/MirDecode.antt): subset parser from serialized `MirFile` bytes (a header and one crate) into upstream `RattleLanguage.Syntax`.
- [Check.antt](src/Check.antt): `Artifact`, `CutPoint`, `CostClaim`, executable `validate : Artifact → Bool`, and theorem `validate_sound : validate a ≡ true → ValidatedArtifact a`, which restates what a successful check established. The block-cost part does not require the blocks to cover the execution.
- [Witness.antt](src/Witness.antt), [WitnessSlice.antt](src/WitnessSlice.antt), [WitnessNeon.antt](src/WitnessNeon.antt), [WitnessSme2.antt](src/WitnessSme2.antt), [WitnessX64.antt](src/WitnessX64.antt): 5 real compiled binaries (1,720B `buf_xor.elf`, 2,336B `slice_vertical.elf`, 1,616B `simd_neon.elf`, 1,824B Darwin Mach-O `simd_sme2.o`, 1,952B `simd_x64.elf`), and `six_profile_cross_arch_binary_equivalence`, which bundles six whole-program checks on fixed inputs, one for each hardware profile (x86-64 AVX2, x86-64 Scalar, ARM64 Linux NEON, Darwin Apple M4 Max `FEAT_SME2`, Darwin Short-SVL fallback, Darwin NEON). [WitnessConj77.antt](src/WitnessConj77.antt) has the other 3 artifacts, from the 77-byte program.

## Running

```bash
# Nix check (39 controls on binaries and cost claims. One corrupts a MIR byte and checks only that it fails to parse)
nix build --no-link -L .#checks.x86_64-linux.validator

# Compares MIR headers and application crates and seven artifacts. The linked MH_EXECUTE isn't rebuilt
bash lab/validator/verify-bytes.sh
```
