# Compiler-emitted MIR-to-AArch64 backend (`arm64-emit` & `Arm64Codegen`)

This milestone moves off hand-assembled ARM64 examples to a modular fork-owned
MIR-to-AArch64 compiler (`lab/backend/arm64/{main,dag,inst,emit}.rt`, built via
`nix/arm64-emit.nix` against `MIR_BASE` without modifying upstream `rattle/`),
paired with a machine-level AnTT compiler-soundness proof
(`lab/backend/arm64/proofs/`, library `Arm64Codegen`).

## What `arm64-emit` compiles

`arm64-emit <darwin|linux|cert> [--max-stack <bytes>]` reads serialized MIR
produced by `rattle mir`:

- Enforces `Closure.Admitted` + `Rules.Machine.BackendAdmitted` (64-bit scalar
  types excluding `u128`/`i128`, `≤ 8` parameters/call arguments, direct
  non-generic acyclic calls, `generics.terms.len() == 0`, well-scoped `Exit`
  depths, no loops, no storage, no `ChooseBits`, `main() -> u8`).
- Computes exact topological ranks, 16-byte-aligned AArch64 frame sizes
  (`frame_size n = 16 + ((n * 8 + 15) / 16) * 16`), and whole-DAG static peak
  stack bounds (`arm64_entry_max_stack = arm64_body_max_stack + 16`), enforcing
  `--max-stack` at compile time (default `65536` bytes).
- Lowers to structured `A64Inst` IR (`inst.rt`) with explicit encodability
  checks (`PAIR_LIMIT = 496` so `ldp x29, x30, [sp], #512` is never emitted;
  `SLOT_LIMIT = 32760` with `x11` indirect fallback for far locals; `cbnz + b`
  trampolines so conditional branches never exceed ±1 MiB; `x18` omitted from
  `Reg`).
- Emits **zero per-call runtime stack guards** for both:
  - **Apple Silicon macOS (`arm64-apple-macos14.0`, Mach-O)**: `_main` entry
    point, Darwin `L...` local labels.
  - **AArch64 Linux (`aarch64-linux-musl`, ELF)**: `_start` entry point with
    `exit_group` (`svc #0`, `x8 = 94`), `.L...` local labels, and explicit
    `.section .note.GNU-stack,"",@progbits`.

## Machine-level AnTT proofs (`Arm64Codegen`)

14 modules, **290 declarations admitted, 0 rejected, 0 holes, 0 notes, 0 warnings**:

- `Ir` & `Inst`: `Reg` excluding `x18` (`all_regs_not_x18`), type-level
  `LdpImmOk` (`≤ 496`, proving `ldp_512_unencodable`), `LdrOffOk` (`≤ 32760`,
  proving `ldr_32768_unencodable`), `MovImmOk`, `MaskOk`, `A64Inst`, `A64Code`,
  `A64Fn`.
- `Machine` & `Lower`: real single-instruction architectural step semantics
  `step_a64` (including `NZCV` flags, 64-bit wrapping, alignment faults,
  hardware `x30` return-address check at `ret`), trapping `exec_a64_guarded`
  vs zero-guard `exec_a64_unguarded`, and full MIR lowering `lower_a64_program`
  + `a64_start`.
- `Values`, `Straight`, `Alu`, `Source`, `Frame`, `Simulate`, `Calls`, `Guards`,
  `Sound`: proves `a64_compiler_sound` and `a64_result_determined` across ALL
  8 64-bit integer widths/signs, `bool`, `unit`, `usize`, `isize`, proving
  unguarded execution == guarded execution (zero traps), exact return bits in
  `x0`, preserved `sp`/`fp`/`lr`, and preserved memory outside
  `[sp - budget, sp)` under `pointer_size ≡ bits64`.
- `Examples`: concrete computation proofs across all widths/signs (including
  `i64 MIN < 1`), frame-edge switching (`60 -> 496B`, `61 -> 512B`, `63 -> 528B`),
  exact tight trap boundary on `Witness.shared` (`128` ok / `127` traps /
  `fuel=2` faults), and concrete inhabitation `sample_sound`.
- **41/41 strict semantic negative controls** rejected at the named theorem in
  `lab/backend/arm64/proofs/check`.

## End-to-end verification

- **Nix sandbox (`checks.x86_64-linux.arm64-emit`)**: compiles and assembles
  Mach-O + ELF objects for all 8 shared fixtures (`answer`, `shared`, `branch`,
  `dag_bits`, `widths`, `blocks`, `frame512`, `args8`) plus `far` (4101 locals
  exercising `add x11, x29, x11`) and `deep` (65712B refused by default budget),
  checks exact budgets (`entry_stack` ok, `entry_stack - 1` refused), zero
  `x18`, zero per-call stack guards, 8 refusal controls (`storage`, `cycle`,
  `nested`, `indirect`, `generic`, `missing`, `wide128`, `params9`), and **6/6
  rebuilt emitter-mutation controls** (`PAIR_LIMIT=512`, `SLOT_LIMIT=32768`,
  printer guard bypass, `x18` emission, budget bypass, block-depth loss).
- **Native Apple Silicon (`lab/backend/arm64/run-native m4max`)**: links and
  executes the emitted Mach-O programs natively on M4 Max hardware (including
  a mutated `lt -> lo` negative control caught by exit code).

## Honest trust boundary

- `inst.rt` and `emit.rt` mirror `Inst.antt` and `Lower.antt` by inspection and
  differential/mutant tests, NOT by a verified extraction proof of the Rattle
  compiler source itself.
- Branch-label printing, assembly text formatting, `llvm-mc`, platform linkers,
  Linux `_start`, and upstream whole-program linking (above per-function
  `fn_sound`) remain in the TCB.
- Memory is modeled as 8-byte aligned words (misaligned accesses fault), and
  source-faulting programs are excluded by the soundness premise.
- Linux ARM64 ELF binaries are assembled and audited on x86-64 Linux; native
  execution is verified on Apple Silicon macOS (`m4max`).
