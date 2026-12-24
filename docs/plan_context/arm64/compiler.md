# Compiler-emitted MIR-to-AArch64 backend (`arm64-emit` & `Arm64Codegen`)

> **Note, 2026-12-24:** counts of declarations and controls here are as of this milestone. Later commits added modules and controls. The emitter is written to follow the scheme that the proofs model, and nothing checks that it does.

This milestone moves off hand-assembled ARM64 examples to a modular fork-owned
MIR-to-AArch64 compiler (`lab/backend/arm64/{main,types,bounds,cost,dag,inst,mem,emit}.rt`,
built via `nix/arm64-emit.nix` against `MIR_BASE` without modifying upstream
`rattle/`), paired with AnTT proofs about a model of the same lowering
(`lab/backend/arm64/proofs/`, library `Arm64Codegen`).

## What `arm64-emit` compiles

`arm64-emit <darwin|linux|cert> [--max-stack <bytes>]` reads serialized MIR
produced by `rattle mir`:

- Enforces `Closure.Admitted` + `Rules.Machine.BackendAdmitted` plus live
  mutable byte storage (`WithStorage` / `[u8; N]` arrays, `AddressOf` +
  `Projection::Element`, `Dereference`, `WriteTo`) and statically bounded
  `while counter < CONSTANT` loops with single-step monotonic progress across
  every back-edge (including nested blocks/continues, outer-counter isolation,
  and block-exit joins).
- Omits runtime bounds checks and stack guards on the strength of its own
  unverified analysis (`bounds.rt`, which refuses an index that it can't bound,
  and a static peak stack `arm64_entry_max_stack` checked against `--max-stack`,
  default `65536` bytes).
- Computes, and does not prove, static `Cost { steps, mem_bytes, peak_mem }` certificates
  (`arm64_max_insts`, `arm64_max_mem_bytes`, `arm64_entry_max_stack`,
  `bounds_checks_eliminated`) computed directly from the emitted `A64Inst`
  stream with overflow-checked `u128` arithmetic.
- Lowers to structured `A64Inst` IR (`inst.rt`) with explicit encodability
  checks (`PAIR_LIMIT = 496` so `ldp x29, x30, [sp], #512` is never emitted;
  `SLOT_LIMIT = 32760` with `x11` indirect fallback for far locals; `cbnz + b`
  trampolines so conditional branches never exceed ±1 MiB; `x18` omitted from
  `Reg`).
- Emits standalone zero-guard code for both:
  - **Apple Silicon macOS (`arm64-apple-macos14.0`, Mach-O)**: `_main` entry
    point, Darwin `L...` local labels.
  - **AArch64 Linux (`aarch64-linux-musl`, ELF)**: `_start` entry point with
    `exit_group` (`svc #0`, `x8 = 94`), `.L...` local labels, and explicit
    `.section .note.GNU-stack,"",@progbits`.

## Machine-level AnTT proofs (`Arm64Codegen`)

24 modules, **427 declarations admitted, 0 rejected, 0 holes, 0 notes, 0 warnings**:

- **Scalar DAG compiler (`Ir`..`Examples`, 15 modules, 290 decls)**: proves
  `a64_compiler_sound` and `a64_result_determined` across all 8 64-bit integer
  widths/signs, `bool`, `unit`, `usize`, `isize`, `x18` exclusion, encodability
  limits (`LdpImmOk ≤ 496`, `LdrOffOk ≤ 32760`), zero traps, exact return bits
  in `x0`, and preserved memory outside `[sp - budget, sp)`.
- **Byte-storage, bounded-loop & `Cost` kernel compiler (`MemInst`, `MemLower`,
  `MemAlu`, `MemExprs`, `MemFor`, `MemFill`, `MemStmts`, `MemLoop`,
  `MemExamples`, 9 modules, 137 decls)**:
  - Models real slot-based AArch64 instructions (`ldrb`/`strb`, `movz`/`movk`,
    `add`/`sub`/`mul`/`and`/`orr`/`eor`/`lsl`/`lsr`, `cmp` + `cset`, `cbnz` /
    `b`), hardware-mapped `[base, base + len)` fault checks (`exec_fault` on any
    out-of-bounds byte access), and fuel-bounded `while`/`do-while` control flow
    (proving termination, not assuming it).
  - Proves `a64_mem_loop_sound` (zero runtime bounds checks, zero faults,
    bit-for-bit `SameBuf` & locals, `OutsidePreserved`, exact retired
    instructions, exact linear `mem_bytes`, `peak_mem` scratch slots, and
    `a64_cost_scaled` bridging `Rules.Cost` to retired AArch64 instructions),
    plus exact `refl` computation. The example `fill_and_xor_stmt`
    returns 32 with fuel 17, and the model faults on it with fuel 16.
- **67/67 strict semantic negative controls** rejected at the named theorem in
  `lab/backend/arm64/proofs/check`.

## End-to-end verification

- **Nix sandbox (`checks.x86_64-linux.arm64-emit`)**: compiles and assembles
  Mach-O + ELF objects for all 15 fixtures (`answer`, `shared`, `branch`,
  `dag_bits`, `widths`, `blocks`, `frame512`, `args8`, `storage`, `buf_xor`,
  `buf_sum`, `buf_inplace`, `arith`, `search`, `far`), verifies exact
  straight-line instruction counts, exact `bounds_checks_eliminated`, zero
  `x18`, zero per-call stack guards, `deep` (65712B refused by default budget),
  **18 refusal controls** (`oob_static`, `oob_step`, `oob_guess`, `and_oob`,
  `and_stuck`, `labeled_continue`, `header_reset`, `double_step`, `loop_reset`,
  `cost_huge`, `loop_stuck`, `cycle`, `nested`, `indirect`, `generic`,
  `missing`, `wide128`, `params9`), and rebuilt emitter-mutation controls.
- **Native Apple Silicon (`lab/backend/arm64/run-native m4max`)**: links and
  executes all 15 Mach-O binaries + 5 mutated binaries natively on M4 Max
  hardware, and verifies actual **hardware retired instruction counts** via
  macOS `proc_pid_rusage` (`ri_instructions` via `count.c`):
  - Exact hits: `answer` 14/14, `shared` 55/55, `branch` 36/36, `frame512`
    829/829, `storage` 25/25, `buf_xor` 2158/2158, `buf_sum` 7679/7679, `arith`
    26430/26430, `far` 20552/20552.
  - Branching upper bounds: `buf_inplace` 15353 ≤ 23543, `search` 52682 ≤ 173656.
  - Padded-loop negative control caught: 2190 > 2158.

## Honest trust boundary

- `Arm64Codegen.MemLoop` proves the AnTT kernel compiler over `Rules.MemLoop`;
  `lab/backend/arm64/*.rt` mirrors the same lowering and analysis scheme and is
  separately verified by differential execution, hardware retired-instruction
  counters, refusal suites, and rebuilt emitter mutants (NOT by verified
  extraction of the `.rt` compiler source itself).
- `mem_bytes` in Phase 1 meters linear byte-buffer `ldrb`/`strb` traffic
  (local frame spills live in `peak_mem`).
- Branch-label printing, assembly text formatting, `llvm-mc`, platform linkers,
  Linux `_start`, and upstream whole-program linking (above per-function
  `fn_sound`) remain in the TCB.
- Linux ARM64 ELF binaries are assembled and audited on x86-64 Linux; native
  execution and hardware instruction counting are verified on Apple Silicon
  macOS (`m4max`).
