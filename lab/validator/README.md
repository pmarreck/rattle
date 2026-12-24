# Binary Checker (`lab/validator/`)

Stages 1–4 (ARM64 Linux scalar, ARM64 NEON SIMD, Darwin Mach-O 64-bit Apple M4 Max `FEAT_SME2`, and x86-64 Linux 256-bit AVX2) decode serialized `MirFile` bytes and linked x86-64 ELF64, AArch64 ELF64 and Darwin Mach-O bytes inside AnTT, then execute the machine code in an instruction model on fixed inputs.

The decoded MIR runs too, by Rattle's own machine semantics, and the binary has to agree with it. One run of the binary, from its start to its exit, has to call `main` once. The checker matches the ordered direct-call observations from `main`, including scalar arguments, results and pointed-to bytes at entry and return. What `main` returns and the exit code have to match too. The worker also runs on its own with other keys. Which function that is, in the MIR and in the binary, comes from the run of the whole program. For certified ELFs, `ValidatedArtifact` covers the no-input run: see `mir_ends`, `calls_traced`, `elf_ran` and `exit_agrees`. The extra-key checks are separate theorems.

The comparison covers `main`'s direct calls, and not the addresses of pointers or the identity of what is called. What those calls call in turn isn't compared, nor is what `main` writes to its own memory outside them. On x86-64 the start code of the SIMD examples makes one call before `main`, to find out what the processor has. The checker knows it only by its position, and doesn't compare it.

`mir_ends` says that Rattle's machine allows this ending. It doesn't say that no other ending is possible. `calls_traced` comes from the same steps, and has no theorem that ties it to the machine.

This is not yet translation validation. It covers the inputs we chose and no others, so `x86_64-emit`, `arm64-emit`, `llvm-mc` and `ld.lld` are still trusted. See the [audit](../../docs/plan_context/audit/round2.md) for the known gaps.

## Modules

- [Reader.antt](src/Reader.antt): fail-closed little-endian binary combinators.
- [Elf64.antt](src/Elf64.antt): subset parser for ELF64 on AArch64 (`EM_AARCH64=183`) and x86-64 (`EM_X86_64=62`), checking magic, 64-bit LE, `ET_EXEC`, `PT_LOAD` bounds, non-executable `PT_GNU_STACK`, and entry bounds.
- [MachO64.antt](src/MachO64.antt): subset parser for 64-bit AArch64 Mach-O, checking `MH_MAGIC_64`, `CPU_TYPE_ARM64`, all `LC_SEGMENT_64` load commands and section bounds, and extracting the unique `__TEXT,__text` section.
- [A64Decode.antt](src/A64Decode.antt) & [A64Exec.antt](src/A64Exec.antt): fail-closed 32-bit AArch64 + 128-bit NEON + Apple M4 Max `FEAT_SME2` Streaming-SVE decoder & operational semantics (x0 to x30, v0 to v31, `z0`/`z1`, `p0`, `PSTATE.SM`, flat `ByteMem`). A Darwin program has to return to its caller with `sp`, x19 to x29 and d8 to d15 as they were.
- [X64Decode.antt](src/X64Decode.antt) & [X64Exec.antt](src/X64Exec.antt): fail-closed variable-length x86-64 + 256-bit AVX2 decoder (enforcing closed-world instruction-boundary branch targets) & operational semantics (`ymm0`/`ymm1`, `avx_dirty`/`vzeroupper`, `cpuid`+`xgetbv`, flat `ByteMem`).
- [silicon](silicon/README.md): one step of each model, compared with what an Apple M4 Max and two AMD processors did, in 497 records.
- [MirDecode.antt](src/MirDecode.antt): subset parser from serialized `MirFile` bytes (a header, `core` functions and one crate) into upstream `RattleLanguage.Syntax`.
- [MirRun.antt](src/MirRun.antt): runs the decoded MIR on `RattleMachine`, and proves that the machine allows the ending that it finds. [Work.antt](src/Work.antt) runs a binary and holds it to the calls that `main` makes there. [MirCore.antt](src/MirCore.antt) has the MIR of the `core` functions that the witnesses call.
- [Check.antt](src/Check.antt): `Artifact`, `CutPoint`, `CostClaim`, executable `validate : Artifact → Bool`, and theorem `validate_sound : validate a ≡ true → ValidatedArtifact a`, which restates what a successful check established. The block-cost part does not require the blocks to cover the execution.
- [Witness.antt](src/Witness.antt), [WitnessSlice.antt](src/WitnessSlice.antt), [WitnessNeon.antt](src/WitnessNeon.antt), [WitnessSme2.antt](src/WitnessSme2.antt), [WitnessX64.antt](src/WitnessX64.antt): 5 real compiled binaries (1,720B `buf_xor.elf`, 2,336B `slice_vertical.elf`, 1,616B `simd_neon.elf`, 1,824B Darwin Mach-O `simd_sme2.o`, 1,952B `simd_x64.elf`), and `six_profile_cross_arch_binary_equivalence`, which bundles six whole-program checks on fixed inputs, one for each hardware profile (x86-64 AVX2, x86-64 Scalar, ARM64 Linux NEON, Darwin Apple M4 Max `FEAT_SME2`, Darwin Short-SVL fallback, Darwin NEON). [WitnessConj77.antt](src/WitnessConj77.antt) has the other 3 artifacts, from the 77-byte program.

## Running

```bash
# Nix check (912 AnTT declarations, 497 of them from hardware records, and 113 controls)
nix build --no-link -L .#checks.x86_64-linux.validator

# Compares MIR headers and application crates and seven artifacts. The linked MH_EXECUTE isn't rebuilt
bash lab/validator/verify-bytes.sh
```
