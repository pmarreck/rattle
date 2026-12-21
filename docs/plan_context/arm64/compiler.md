# Compiler-emitted MIR-to-AArch64 backend (`arm64-emit` & `Arm64Codegen`)

This milestone moves off hand-assembled ARM64 examples to a real fork-owned
MIR-to-AArch64 compiler (`lab/backend/arm64/emit.rt`, built via `nix/arm64-emit.nix`
against `MIR_BASE` without modifying upstream `rattle/`), paired with general
AnTT lowering soundness proofs (`lab/backend/arm64/proofs/`, library `Arm64Codegen`).

## What `arm64-emit` compiles

`arm64-emit <darwin|linux|cert>` reads real serialized MIR produced by `rattle mir`:

- Enforces the `Closure.Admitted` call-DAG restriction (scalar types, direct
  non-generic acyclic calls, `generics.terms.len() == 0`, no loops, no storage,
  no `ChooseBits`, `main() -> u8`).
- Computes exact topological ranks, per-function 16-byte-aligned frame sizes
  (`frame_size locals = ((locals + 3) / 2) * 16`, preserving `fp`/`lr` plus
  8-byte slots per local), and whole-DAG static peak stack bounds
  (`arm64_body_max_stack`, `arm64_entry_max_stack = arm64_body_max_stack + 16`).
- Emits **zero per-call runtime stack guards** (no `_overflow` branch or `cmp sp`
  in any emitted function), justified by `Arm64Codegen.Lower.dag_zero_guards`
  and `Rules.Dag.static_bound_eliminates_guards`.
- Emits **`x18`-free** AArch64 assembly for both:
  - **Apple Silicon macOS (`arm64-apple-macos14.0`, Mach-O)**: `_main` entry
    point, Darwin ABI symbol prefixes, linked zero-CRT via
    `clang -arch arm64 -nostdlib -lSystem -e _main` (linker ad-hoc signed,
    `codesign --verify --strict`).
  - **AArch64 Linux (`aarch64-linux-musl`, ELF)**: `_start` entry point with
    direct Linux `exit_group` syscall (`svc #0` with `x8 = 94`).

## End-to-end verification

Verified in Nix sandbox (`checks.x86_64-linux.arm64-emit`, assembling both
Mach-O and ELF objects via `llvm-mc`, verifying zero `x18`/`w18` in
`llvm-objdump -d`, zero per-call stack guards, and x86-64 reference agreement)
and natively linked + executed on Apple Silicon `m4max`:

| Fixture | Functions | `arm64_entry_max_stack` | x86-64 exit | Native `m4max` Mach-O exit |
| --- | --- | --- | --- | --- |
| `lab/determinism/mir/answer.rt` | 1 | 112 B | 42 | 42 |
| `lab/determinism/mir/shared.rt` | 3 | 320 B | 42 | 42 |
| `lab/determinism/mir/branch.rt` | 2 | 224 B | 13 | 13 |
| `lab/backend/arm64/fixtures/dag_bits.rt` | 4 | 416 B | 142 | 142 |

All 6 refusal controls (`storage.rt`, `cycle.rt`, `nested.rt`, `indirect.rt`,
`generic.rt`, `missing.rt`) exit `1` with empty stdout and exact diagnostics.

## General AnTT lowering proofs (`Arm64Codegen`)

| Module | Declarations | What is proved |
| --- | --- | --- |
| `Arm64Codegen.Ir` | 9 | Register set `Reg` structurally excluding platform register `x18` (`all_regs_not_x18`), 16-byte-aligned non-empty frame sizing (`frame_size`, `frame_aligned`, `frame_nonempty`, `frame_fits_locals`), and exact 64-bit `movz`/`movk` materialization (`mov_u64_exact`) |
| `Arm64Codegen.Lower` | 18 | General soundness of lowered unary/binary operations (`not_u8_sound`, `not_bool_sound`, `bit_and_u8_sound`, `bit_or_u8_sound`, `bit_xor_u8_sound`, `cmp_u8_sound`, `sxtb_matches_from_bits`, `cmp_i8_sound`, `bool_ops_sound`) and whole-DAG zero-guard composition (`arm64_cost`, `arm64_entry_bound`, `dag_zero_guards`) connecting `Arm64Codegen.Ir.frame_size` to `Rules.Dag.static_bound_eliminates_guards` and `Rules.Agree.dag_deterministic` |
| `Arm64Codegen.Lib` | 0 | Re-export module |

Total: **3 modules, 27 declarations admitted, 0 rejected, 0 warnings, 0 holes**
(2.41 s in Nix sandbox `checks.x86_64-linux.arm64-codegen`), with **9/9 semantic
negative controls** rejected (`all_regs_not_x18`, `frame_fits_locals`,
`frame_aligned`, `mov_u64_exact`, `bit_xor_u8_sound`, `not_u8_sound`,
`sxtb_matches_from_bits`, `cmp_u8_sound`, `dag_zero_guards`).

## `m4max` Apple Silicon hardware & extension baseline

Recorded on `m4max` (Apple M4 Max, 16 cores, 128 GB RAM, macOS 27.2.1,
`hw.pagesize = 16384`, `hw.cachelinesize = 128`, Nix 2.24.10):

- **Standard ARM64 extensions (`= 1`)**: `AdvSIMD`/`NEON`, `FEAT_FP16`,
  `FEAT_LSE`, `FEAT_LSE2`, `FEAT_LRCPC`/`LRCPC2`, `FEAT_AES`, `FEAT_PMULL`,
  `FEAT_SHA1`/`SHA256`/`SHA3`/`SHA512`, `FEAT_CRC32`, `FEAT_DotProd`,
  `FEAT_I8MM`, `FEAT_BF16`, `FEAT_BTI`, `FEAT_PAuth`/`PAuth2`/`FPAC`.
- **Apple Silicon / ARMv9 SME (`= 1`)**: `FEAT_SME`, `FEAT_SME2`,
  `FEAT_SME_F64F64`, `FEAT_SME_I16I64`, `SME_B16F32`, `SME_BI32I32`,
  `SME_F16F32`, `SME_F32F32`, `SME_I16I32`, `SME_I8I32`. (`FEAT_SVE = 0`.)

## Remaining trust boundary

- `arm64-emit` currently trusts `llvm-mc` for text-to-object encoding and
  Apple/Linux linkers for executable layout, and lowers the admitted scalar
  call-DAG subset (no loops, no mutable byte storage yet).
- Next milestones: matching zero-guard x86-64 backend + cross-architecture
  equivalence proof (`x86-64 ELF == ARM64 ELF == ARM64 Mach-O == MIR`),
  then live mutable byte storage + bounded loops with compile-time bounds-check
  elimination, followed by verified SIMD + standard ARM64 + Apple SME/SME2
  capability dispatch with proved fallback.
