# Compiler-emitted zero-guard MIR-to-x86-64 backend & cross-architecture equivalence (`x86_64-emit`, `X64Codegen`, `CrossArch`, `CrossArchMem`)

> **Note, 2026-12-24:** counts of declarations and controls here are as of this milestone. The theorems are about hand-written AnTT models, and not about the emitted binaries or real processors.

This milestone pairs the ARM64 backend with a matching modular fork-owned
MIR-to-x86-64 compiler (`lab/backend/x86_64/{main,types,bounds,cost,dag,inst,emit}.rt`,
built via `nix/x86_64-emit.nix`), an AnTT proof library about a model of
the lowering (`X64Codegen`), and theorems that the models of the two machines agree
(`CrossArch` for scalar call DAGs and `CrossArchMem` for live byte storage,
bounded loops, and `Cost` bounds) about the AnTT models `X64Inst`/`X64MemInst`
and `A64Inst`/`A64MemInst` of two 64-bit
targets (`x86_64` 4 KiB pages vs Apple Silicon M4 Max 16 KiB pages).

## What `x86_64-emit` compiles

`x86_64-emit <linux|cert> [--max-stack <bytes>]` reads serialized MIR produced
by `rattle mir`:

- Enforces the exact same `Closure.Admitted` + `Rules.Machine.BackendAdmitted`
  subset plus live mutable byte storage (`WithStorage` / `[u8; N]`) and
  statically bounded `while counter < CONSTANT` loops as `arm64-emit` (using
  the same unproved `types.rt` / `bounds.rt` / `cost.rt` analysis).
- Omits runtime array bounds checks, trusting that analysis (`bounds_checks_eliminated`
  and exact `cmpq` count parity with loop/comparison operations only) and emits
  **zero per-call runtime stack guards** (enforcing `--max-stack`, default
  `65536` bytes, at compile time).
- Computes static `Cost { steps, mem_bytes, peak_mem }` certificates
  (`x64_max_insts`, `x64_max_mem_bytes`, `x64_entry_max_stack`,
  `bounds_checks_eliminated`) computed directly from the emitted `X64Inst`
  stream (`SetccRax` = 2 instructions, `SubRsp(0)` = 0, overflow-checked `u128`
  monoid composition).
- Lowers to structured `X64Inst` IR (`inst.rt`) with explicit displacement and
  frame-decrement bounds (`off ≤ 2^31`, `subq ≤ 2^31 - 16`), omitting baseline's
  `%r15` stack-guard register from `Reg`.
- Emits standalone zero-libc Linux ELF assembly (`_start` running
  `andq $-16, %rsp`, `call _rattle_fn_main`, `movzbl %al, %edi`, `exit_group`
  syscall `231`), explicit `.section .note.GNU-stack,"",@progbits` (`RW`
  non-executable stack), and zero runtime guards.

## Machine-level AnTT proofs (`X64Codegen`, `CrossArch`, `CrossArchMem`)

13 modules, **249 declarations admitted, 0 rejected, 0 holes, 0 notes, 0 warnings**:

| Module | Declarations | What is proved |
| --- | --- | --- |
| `X64Codegen.Ir`..`Lower` | 134 | Scalar DAG compiler soundness (`x64_compiler_sound`): `%r15`-free `Reg`, Intel SDM `RFlags`, all 10 `SETcc` conditions, `sext_preserves_signed`, hardware `call`/`ret` return-address verification, exact `%rax`/`%rdi` exit byte, zero traps, preserved `rbp` & outside memory |
| `X64Codegen.CrossArch` | 7 | **`cross_arch_machine_equivalent`** & **`x64_apple_m4_machine_equivalent`** composing `x64_compiler_sound`, `Arm64Codegen.Sound.a64_compiler_sound`, and `Rules.Agree.dag_deterministic` under `pointer_size ≡ bits64` only |
| `X64Codegen.MemMachine` | 41 | Slot-based (`loc`/`tmp`/`ctr`/`ptr`), hardware-mapped (`mapped` faulting on any OOB `movzbq`/`movb`), fuel-bounded (`run_x64m_while`, `run_x64m_do_rdx`) x86-64 machine model, lowering from `Rules.MemLoop`, exact `x64_stmt_insts` / `x64_scratch_bytes` / `x64_static_cost`, `x64_cost_scaled`, and `lower_binop_sound` |
| `X64Codegen.MemExprs` | 14 | Slot-isolation (`Spared`, `Unused`, `X64Rep`), expression soundness (`x64_expr_ok`), and fuel-bounded fill-loop soundness (`x64_fill_loop_ok`) |
| `X64Codegen.MemLoop` | 23 | Fuel-bounded `while` loop (`x64_for_ok`), statement (`x64_stmt_ok`), and top-level **`x64_mem_loop_sound`** (zero bounds checks, zero faults, exact `mem_bytes`, retired instruction & scaled `Cost` bounds, `OutsidePreserved`), plus exact `refl` computation (`x64_fill_xor_exact`: `peak_mem = 32 B`, exact `insts`) and live fault witnesses (`x64_oob_store_faults`, `x64_too_little_fuel`) |
| `X64Codegen.CrossArchMem` | 6 | **`cross_arch_mem_loop_equivalent`** composing slot-based, fault-checked, fuel-bounded `X64Codegen.MemLoop` and `Arm64Codegen.MemLoop` across arbitrary 64-bit buffer base addresses (`SameBuf`, `same_locals_out`, `OutsidePreserved`, and both targets' `CostLe` & `scale_cost` bounds), instantiated on `fill_and_xor_stmt` at `4096` (x86-64 4 KiB page) vs `16384` (M4 Max 16 KiB page) |
| `X64Codegen.Examples` | 24 | Scalar concrete computations across all widths/signs, tight guard traps on `Witness.shared` (`112` ok / `111` traps), and `sample_cross_arch_sound` |
| `X64Codegen.Lib` | 0 | Re-export module |

**43/43 strict semantic negative controls** rejected at the named theorem in
`lab/backend/x86_64/proofs/check` (excluding knock-on `DependsOnUnadmitted`).

## End-to-end verification (`checks.x86_64-linux.x86_64-emit`)

- Compiles, assembles, links standalone (zero-libc `ld -static -nostdlib`), and
  **natively executes** all 15 fixtures (`answer`, `shared`, `branch`,
  `dag_bits`, `widths`, `blocks`, `frame512`, `args8`, `storage`, `buf_xor`,
  `buf_sum`, `buf_inplace`, `arith`, `search`, `narrow_cmp`):
  - Matches Rattle baseline exit codes on every program while verifying baseline
    emits `%r15` guards and `x86_64-emit` emits zero guards (`r15`, `ud2`,
    `_overflow`, `cmp.*rsp` absent) and exact zero-bounds-check `cmpq` counts.
  - Verifies exact straight-line instruction bounds (`answer`, `storage`), exact
    `narrow_cmp` (`66 >= 66`), exact `bounds_checks_eliminated` & `mem_bytes`
    parity with `arm64-emit` (`buf_xor` 3/49, `buf_sum` 3/194, `buf_inplace`
    6/515, `arith` 7/5148, `search` 6/4163), exact static stack budgets, and
    explicit `RW` `GNU_STACK`.
- Runs **19 admission refusal controls** (all 18 shared fixtures plus post-step
  nested outer-counter reset) and bad CLI checks.
- Rebuilds and executes **9 real emitter-mutation negative controls** (`sext`,
  `cmp_lt`, `byte_mul`, `budget`, `depth`, `bce`, `loop_stuck`, `loop_reset`,
  `one_trip`) — all 9 caught cleanly.

## Honest trust boundary

- `X64Codegen.MemLoop` and `CrossArchMem` prove the AnTT kernel compilers over
  `Rules.MemLoop`; `lab/backend/x86_64/*.rt` mirrors the same lowering and
  analysis scheme and is separately verified by differential execution, exact
  `cmpq`/instruction checks, refusal suites, and rebuilt emitter mutants (NOT by
  verified extraction of the `.rt` compiler source itself).
- `mem_bytes` in Phase 1 meters linear byte-buffer `movzbq`/`movb` traffic
  (local frame spills live in `peak_mem`).
- Assembly text formatting, `llvm-mc`, `ld`, Linux `exit_group` syscall, and
  whole-program linking above per-function `Rules.Stmt.fn_sound` remain in the
  TCB.
