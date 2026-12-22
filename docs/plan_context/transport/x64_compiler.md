# Compiler-emitted zero-guard MIR-to-x86-64 backend & cross-architecture equivalence (`x86_64-emit`, `X64Codegen`, `CrossArch`)

This milestone pairs the ARM64 backend with a matching modular fork-owned
MIR-to-x86-64 compiler (`lab/backend/x86_64/{main,dag,inst,emit}.rt`, built via
`nix/x86_64-emit.nix`), a machine-level AnTT proof library (`X64Codegen`), and a
genuine **cross-architecture machine equivalence theorem** (`CrossArch`)
connecting real `X64Inst` execution and real `A64Inst` execution across distinct
64-bit targets (`x86_64` 4 KiB pages vs Apple Silicon M4 Max 16 KiB pages).

## What `x86_64-emit` compiles

`x86_64-emit <linux|cert> [--max-stack <bytes>]` reads serialized MIR produced
by `rattle mir`:

- Enforces the exact same `Closure.Admitted` + `Rules.Machine.BackendAdmitted`
  subset as `arm64-emit`, computes identical DAG certificates, and enforces
  `--max-stack` at compile time (default `65536` bytes).
- Lowers to structured `X64Inst` IR (`inst.rt`) with explicit displacement and
  frame-decrement bounds (`off ≤ 2^31`, `subq ≤ 2^31 - 16`), omitting baseline's
  `%r15` stack-guard register from `Reg`.
- Emits standalone zero-libc Linux ELF assembly (`_start` running
  `andq $-16, %rsp`, `call _rattle_fn_main`, `movzbl %al, %edi`, `exit_group`
  syscall `231`), explicit `.section .note.GNU-stack,"",@progbits` (`RW`
  non-executable stack), and **zero per-call runtime stack guards** (contrasted
  in `check` against Rattle's baseline ELF which emits `%r15` stack guards).

## Machine-level AnTT proofs (`X64Codegen` & `CrossArch`)

9 modules, **165 declarations admitted, 0 rejected, 0 holes, 0 notes, 0 warnings**:

| Module | Declarations | What is proved |
| --- | --- | --- |
| `X64Codegen.Ir` | 25 | `Reg` excluding `%r15` (`all_regs_not_r15`) and dedicated `rsp`/`rbp`, Intel SDM `RFlags` (`ZF/SF/CF/OF`), all 10 `SETcc` conditions proved across all 64-bit unsigned (`cmp64_unsigned_sound`) and signed (`cmp64_signed_sound`) integers, aligned frame sizing, `movabs_exact` |
| `X64Codegen.Inst` | 2 | Structured `X64Inst` with type-level constraints (`imm < 2^64`, `SlotOffOk`, `StackAlignOk`) and `X64Code` |
| `X64Codegen.Machine` | 18 | Concrete `X64State`, `sext_preserves_signed` (`i8/i16/i32/i64`), `step_x64`, `exec_x64_code`, `exec_x64_fn` modeling hardware `call` return-address push at `rsp - 8`, `ret` return-address verification (faulting on tamper), post-epilogue `%rax`, and trapping guarded vs zero-guard execution |
| `X64Codegen.Ops` | 20 | `lower_rvalue` soundness across all 8 64-bit integer widths/signs and all 10 boolean operators |
| `X64Codegen.EvalExpr` | 28 | `FrameInv` (preserving saved `rbp`, saved return address, all memory outside `[floor, init_rsp)`, and all typed local slots), `x64_load_op_sound`, `x64_rvalue_sound` |
| `X64Codegen.Lower` | 41 | `lower_stmt`/`lower_body`, `exec_x64_start` (`andq $-16, %rsp` -> `call` -> `movzbl %al, %edi`), `x64_fn_sound`, `x64_node_sound`, `x64_returns_u8`, and `x64_compiler_sound` returning `X64Outcome` (exact `%rax` and `%rdi` exit byte, zero traps, preserved `rbp` and memory outside `[floor, init_st.rsp)`) |
| `X64Codegen.CrossArch` | 7 | `eval_admitted_value_cost_indep`, **`cross_arch_machine_equivalent`** composing `x64_compiler_sound`, `Arm64Codegen.Sound.a64_compiler_sound`, and `Rules.Agree.dag_deterministic` under `pointer_size ≡ bits64` only, plus explicit **`x64_apple_m4_machine_equivalent`** (`x86_64` 4 KiB pages vs `apple_m4_target` 16 KiB pages) and `cross_arch_bounds` |
| `X64Codegen.Examples` | 24 | Concrete computation proofs across all widths/signs (including `i64 MIN < 1`), tight guard traps on `Witness.shared` (`112` ok / `111` traps aligned; `128` ok / `126` traps unaligned-15), and concrete inhabitation **`sample_cross_arch_sound`** on `Arm64Codegen`'s 61-local `sample` |
| `X64Codegen.Lib` | 0 | Re-export module |

**24/24 strict semantic negative controls** rejected at the named theorem in
`lab/backend/x86_64/proofs/check` (excluding knock-on `DependsOnUnadmitted`).

## End-to-end verification (`checks.x86_64-linux.x86_64-emit`)

- Compiles, assembles, links standalone (zero-libc `ld -static -nostdlib`), and
  **natively executes** all 8 shared fixtures (`answer`, `shared`, `branch`,
  `dag_bits`, `widths`, `blocks`, `frame512`, `args8`):
  - Matches Rattle baseline exit codes on every program while verifying baseline
    emits `%r15` guards and `x86_64-emit` emits zero guards (`r15`, `ud2`,
    `_overflow`, `cmp.*rsp` absent).
  - Verifies exact static budget (`entry_stack` passes, `entry_stack - 1`
    refused), explicit `RW` `GNU_STACK` (non-executable), and identical DAG
    certificates against `arm64-emit`.
- Runs all 8 admission refusal controls (`storage`, `cycle`, `nested`,
  `indirect`, `generic`, `missing`, `wide128`, `params9`) and bad CLI checks.
- Rebuilds and executes **4 real emitter-mutation negative controls** (`movsbq
  -> movzbq` on `widths`, `Cond::L -> Cond::Ge` on `dag_bits`, budget check
  bypass on `frame512`, block-depth loss on `blocks`) — all 4 caught cleanly.

## Honest trust boundary

- `inst.rt` and `emit.rt` mirror `Inst.antt` and `Lower.antt` by inspection and
  differential/mutant tests, NOT by a verified extraction proof of the Rattle
  compiler source itself.
- Assembly text formatting, `llvm-mc`, `ld`, Linux `exit_group` syscall, and
  whole-program linking above per-function `Rules.Stmt.fn_sound` remain in the
  TCB.
- Source-faulting programs are excluded by the soundness premise, and memory is
  modeled as word-addressed 64-bit slots (matching the scalar-only subset; byte-
  addressable linear storage and bounded loops are the next milestone).
