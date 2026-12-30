# Adversarial audit of 2515be00c

> **December 30 clarification.** The zlib findings below concern the small [cost checker fixture](../../../lab/codec/codec_cost_tests/). The audit uses its original names. The [upstream zlib implementation](../../../rattle/examples/zlib/) is a separate program.

These are dated reports from 2026-12-24, kept as they were written, with later notes marked. The results were not all run again by a second reviewer.

What the second audit found, how to reproduce it, and what each fix has to refuse.

# Opus 5.6 Round 2 Adversarial Audit (HEAD 2515be00c)


## Verdict

Do not publish the `#![bounded]` loop claim or the "MIR to binary translation validation" claim as they stand.

1. **`#![bounded]` is still unsound.** The Stage 5 compiler accepts linear step bounds for loops that never terminate.
2. **The validator does not relate the MIR to the binary.** I replaced the MIR in `WitnessConj77` with a different program's MIR and all 277 declarations were still admitted.

The three Round 1 loop exploits are fixed. The zlib decompressor agreed with the reference library on every case I ran. Its contract, however, says almost nothing about decoding.

"Ran" below means I executed it. "Read" means source inspection only.

## P0-1. A labeled block launders a stale progress fact (ran)

`check_loop_progress`, `Statement::Block`, `bounded.rt:2532`. When a block has early exits, the code clears `nz` and `nz_cond` but leaves `env` alone. `env` then holds only the facts of the path that reached the end of the block. `t -> NextUp(i, 1)` survives a `break 'b` path on which `t = i`, so the later `i = t` counts as progress.

M13 made this easier to reach: `Cond` now keeps the live branch's `env` (`:2438`, `:2443`) when the other branch exits. That is right locally, but the exiting branch's `env` is never merged at the block's end.

```rust
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 } cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        'b: { if k == 0 { t = i; break 'b; } t = i + 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
```

| Variant | Stage 5 `theorem` | Native, `f(3, 0)` |
|---|---|---|
| Control: `while i < n { i = i + 1; }` | accepted | exits 0 |
| Control: both paths set `t = i + 1` | accepted | exits 0 |
| As above | **accepted** | still running at 5 s |
| `i = 'b: { if k == 0 { break 'b i; } i + 1 };` | **accepted** | still running at 5 s |
| Countdown, `t = i` / `t = i - 1` | **accepted** | still running at 5 s |
| `match k { 0 => { t = i; break 'b; } _ => {} }` | **accepted** | still running at 5 s |
| Early path sets `t = i.wrapping_sub(1)` | **accepted** | not run |

The first six used the no-core `bounded.sh` setup with `native.List.lengths` as the tactic. The last used a core interface and contracts I built with Stage 5. The native binaries came from the older `rattle/build/rattle`.

**Fix.** Store `env`, `nz` and `nz_cond` in `StepFrame` at every exit and intersect them at the block's end. The minimum fix is what `analyze_body` already does at `:1647`: invalidate every local assigned in the block. Add all five variants as negative tests.

**Better fix.** This is the fourth hole of the same kind in the hand-written recognizer. `#[total]` already asks AnTT for a decreasing measure on every back edge. With measure `n - i` it accepted the sound loop and refused this exploit. Take the trip count from that proved measure and the recognizer leaves the trusted base. Until then, require `#[total]` on any bounded function that contains a loop.

*Note after a later review: a loop measure proves progress. A numerical bound also needs a bound on the initial measure and on the cost of each iteration.*

## P0-2. The validator checks the MIR and the binary separately (ran)

You asked whether this gap exists. It does. Every `validate_*` does `elim (decode_mir ..) [ none -> false | some _ -> ... ]` and discards the program (`Check.antt:112`, `WitnessConj77.antt:553,587,620`, `WitnessX64.antt:145`, `WitnessSme2.antt:136`). The expected exit code, 171 or 73, is typed in by hand. `ValidatedArtifact` has no field relating `mir_program` to `final_state`.

| Mutation, binaries unchanged | Full project check |
|---|---|
| `c77_mir_app` byte 879, key `49 -> 50`: the MIR now means another program | **277 admitted, 0 not** |
| Whole MIR header and crate replaced by `buf_xor`'s | **277 admitted, 0 not** |
| `cutpoints = []` in `buf_xor_artifact` | **277 admitted, 0 not** |
| Control: `smstart -> nop` at `0x5d4` | refused, 3 not admitted |

- What is proved: these bytes, run on this model, give this result for these inputs.
- What is not proved: that they implement this MIR. Only `verify-bytes.sh` connects the two, by rerunning the emitter, which is the component the README calls untrusted. (Added later: the replay scripts are separate evidence of the same kind, since they rebuild and compare some of the artifacts.)
- `byteflip_mir` tests the parser, not correspondence.
- The cutpoint bridge is vacuous. It never requires the blocks to cover execution, so an empty list costs 0 and passes. The execution counters in `run_elf_steps` do the real work.
- Coverage is five `(k1, k2)` pairs on one buffer, not all inputs.

## P1-1. Mach-O: "linked `MH_EXECUTE`" is not a proof about a fresh process (ran)

Each of these also passes with 277 admitted, 0 not:

| Mutation | Why it matters |
|---|---|
| `__TEXT` `vmaddr` low word `0 -> 0x4000` at `0x80` | `_vmaddr` and `_fileoff` are parsed and ignored (`MachO64.antt:118,120`), so nothing says the loader maps the decoded bytes at the decoded addresses. |
| `adrp x11` page moved at `0x5a8` | `di_adrp` drops its target and always returns `cap_addr`. |
| `__data` word `-1 -> 0` | The initial capability is never read from the image. |
| Stub `adrp` at `0x9a8` changed | Stub bytes are never decoded. |
| `__got` section type `6 -> 9` (`S_MOD_INIT_FUNC_POINTERS`) at `0x228` | Initializers that run before `main` are not refused. |
| `ldp d14, d15 -> nop` at `0x5fc` | Losing a callee-saved register breaks the ABI unnoticed. |

The shipped image starts the capability word at `ff ff ff ff`, so a fresh process takes the cold `_sysctlbyname` path. The theorems start from `sme2_cap = 1` or `0`, a warm state. The matrix discloses this for cost, but the validator text says whole program.

**Your integrity question: yes, there is a gap.** Neither `verify-bytes.sh` nor `replay.sh` mentions `c77_macho_exec_chunks`. The hardware option links a new binary and checks only its exit code. So "removes `ld64` from the TCB" does not hold. Also, the matrix says the Nix check runs `verify-bytes.sh`. I found no reference to it in `nix/`, `test` or `lab/validator/check`.

## P1-2. ISA model disagreements

- **x86 `imm8` is not sign-extended (ran).** `83 /7 ib`, `83 /4 ib`, `48 83 ec ib` and `48 83 c6 ib` pass the raw byte through (`X64Decode.antt:165,167,301,302`). These bytes are proved to exit 2 in your model and exit **1** on this x86-64 CPU:
  `b8 80 00 00 00  83 f8 80  74 07  b8 01 00 00 00  eb 05  b8 02 00 00 00  0f b6 f8  b8 e7 00 00 00  0f 05`
  LLVM disassembles `83 f8 80` as `cmpl $-0x80, %eax`. I exercised only the `cmp` form. Refuse `imm >= 128` or sign-extend it.
- **`smstart` and `smstop` preserve `v0`/`v1` in the model.** I proved that `dup v1; smstart; smstop; str q1` stores the old value (ran). The Arm architecture zeroes the vector registers on each `PSTATE.SM` change (from my knowledge of the architecture; I did not run it on Apple hardware).
- **The `d8..d15` spills never write memory or track values (read).** `drop_ldp` above is the consequence.
- **`vmovd %r9d, %xmm1` keeps only the low byte (read).** Harmless while a broadcast always follows.
- **Uninitialized stack reads as 0 (read).**

I did not find a shipped binary that hits the `imm8` or `smstart` cases. They matter once the decoder meets other programs. `isa-oracle` covers the vector words and scalar byte XOR, not flags, immediates, branches or mode-change effects.

## P1-3. The zlib contracts do not specify decompression (ran)

`zlib_decompress_fixed` and `zlib_decompress_stored` with the body `{ 0 }`, and `zlib_compress_stored` returning `data.len() + 11` without writing anything, satisfy your exact contracts under `#![total]` and `#![bounded]`. A control with a stronger postcondition was refused.

So "RFC functional equivalence" is proved for `adler32`, `crc32` and `is_zlib_header`, not for the codecs. `decode_slice` in pb3b has the same shape: bounds only, not linked to `roundtrip_list` (read).

*Note after a later review: these three agree with the local definitions in `specs/Lib.antt`, under their preconditions and without a preset dictionary.*

The implementation did well. I compared it with reference zlib on 62 cases: empty input, runs of 259 and 600, a back-reference of more than 300 bytes, random periodic data, and capacities of exact, +5 and -1. All agreed, 36 decodes and 26 expected rejections. A broken Huffman constant was caught. It returns 0 for multi-block, stored and dynamic streams, the same value as corruption, so the name and docs should say so.

Add `ensures { result != 0 -> inflate_fixed stream.now = Some (take (result - 1) out.new) }` and a round trip for the stored codec. Upstream's zlib specification is the natural source.

## What held

- Round 1 exploits A, B and C: refused, with the right diagnostics.
- Unguarded variable stride, and a stride zeroed on a `break 'b` path: refused. Clearing `nz` works. Only `env` was missed.
- Reassigning a slice local on a `break 'b` path, then calling a parametric callee: refused. The plain slice copy is accepted.
- Slice written, then passed to a callee whose cost depends on its contents: I expected an undercount and was wrong. Cost goals quantify over all arguments and ignore `requires`, so a contents-dependent bound is refused at the callee.
- Not retested: your Round 1 fixes to SIMD data flow, `verify_words.sh` and `u128`.

## Wording to change now

- "Proved end-to-end across all 6 profiles" -> "six binaries executed in an AnTT ISA model on fixed inputs". (Added later: the full suite has eight artifacts.)
- "Zero trust in emitters/assembler/linker" -> remove until P0-2 is closed.
- Matrix arrows 2 and 7, "Closed" -> "parsed" and "executed on fixed inputs".
- "RFC functional equivalence" for the decompressor -> "bounded, total, tested against zlib".

## Next step for the final peak

**Make the validator compute its expectation from the decoded MIR.**

1. **Now:** write an executable MIR evaluator in AnTT over the `Program` you already decode. Delete the hand-typed 171, and make `validate` compare exit code and final buffer with the evaluator. Both MIR mutants above must then fail. Make them permanent controls.
2. **Then:** prove the evaluator agrees with `RattleDenotation`, so the frontend's `ensures` applies to the same object.
3. **Then:** replace concrete runs with a per-block simulation relation over symbolic inputs. Cutpoints become real: they must cover every reachable block and carry the invariant.
4. **Then:** charge cost per simulated block. This joins MIR steps to retired instructions and drops the second metric.

Steps 3 and 4 are what generalize to arbitrary crates. More profiles, larger showcase buffers or more codecs will not. For x86-64, look first at upstream's `compiler/backend/refinement`, which already relates MIR to ELF.

**Order:** P0-1 fix and tests, wording, step 1, `imm8` and Mach-O mapping checks, zlib postcondition, steps 2 to 4.

## Limits

- I did not run `nix build`, `./test`, `bounded_test`, `replay.sh` or anything on Apple hardware.
- Prover probes used the Stage 5 compiler built from this commit. The zlib checks used the older `rattle/build/rattle` with its matching Bazel core.
- No repository file was changed except this note. `.gitignore` was already modified.


# Follow-up on the first audit's fixes

# Opus 5.6 follow-up: Round 1 fixes verified, one incomplete



## Verdict

Every original Round 1 attack now fails. One fix is incomplete: 64-bit `core` leaves are still undercharged for space. Three new SIMD mutants also survive.

| Round 1 finding | Result now |
|---|---|
| Loop exploits A, A2, B, B3, C | All refused by the Stage 5 compiler, sound control accepted |
| SIMD ALU, setup and `smstart`/`smstop` mutants | All refused. Baselines: 579 and 363 admitted, 0 not |
| `verify_words.sh` AND/OR swap | Caught. Four more swaps also caught: NEON AND/OR, `ldr`/`str q0`, `stp` order, `smstart`/`smstop` |
| `u128` leaves | `to_le_bytes`, `wrapping_add`, `leading_zeros` and `i128::rotate_left` refused |
| `eval_mir_while` fuel | Faults. Restoring the old line leaves 7 declarations not admitted |

Your `check` scripts for the ARM64 proofs, x86-64 proofs and rules all exit 0. I did not run `bounded_test`.

## 1. 64-bit leaf space is still too low

`core_leaf_cost` charges integer leaves 32 bytes of space. With `cost space { 0 }`, the prover reports what it computes for minimal user functions:

| Body | Computed space |
|---|---|
| `fn mine(a: u64) -> u32 { a as u32 }` | 72 |
| `fn mine(a: u64, b: u64) -> u64 { a ^ b }` | 80 |

So this is accepted, as 80 for the caller's own frame plus 32 for the leaf:

```rust
#![bounded]
fn f(a: u64, b: u64) -> u64
    cost steps { 40 } cost mem_bytes { 0 } cost space { 112 }
{ a.saturating_add(b) }
fn main() -> u8 cost steps { 10 } cost mem_bytes { 0 } cost space { 64 } { 0 }
```

A two-argument leaf frame should add at least 80, giving 160. The error is a constant, about 48 bytes here, and does not grow with input. My Round 1 note reported this only for `u128`, so removing `u128` fixed the example and not the cause.

The slice leaves (48 bytes of space) come from the same hand-written table. I did not measure their bodies.

**Fix:** compute each leaf's cost from its real MIR body with the same `frame_bytes` rule, or give the `core` functions checked `cost` clauses. If inlining is the reason for 32, state that in the metric and prove it. Raising the constants only moves the problem.

## 2. Three SIMD mutants survive

Each changes one line of `Simd.antt`, and the full project still passes with 0 not admitted.

| Mutation | Project |
|---|---|
| `a64_sme_epilog`: `ami_ldp_d14_d15, ami_ldp_d12_d13` -> `ami_nop, ami_nop` | ARM64 |
| `a64_neon_prolog`: `ami_neon_cmp, ami_neon_bhi` -> `ami_nop, ami_nop` | ARM64 |
| x86 AVX2 prolog: `xi_cmp_32, xi_ja_tail` -> `xi_nop, xi_nop` | x86-64 |

- **Register restore:** track the values of `d8` to `d15` and require them unchanged at exit. The binary validator misses this too (`drop_ldp` in Round 2).
- **Compare and branch:** these cost an instruction but decide nothing. Loop entry and trip counts are chosen by the surrounding definitions. Either model flags and branch outcomes, or say in the docs that control flow is assumed at this layer. The binary validator does execute branches, on fixed inputs.

Four other new mutants were refused: scalar ALU to `nop`, AND modeled as OR, `dup v1` to `nop`, and `vmovd` to `nop`.

## Suggested order

1. Round 2 P0-1 (`break 'b` keeps a stale `env`) and P0-2 (MIR never compared with the binary).
2. Leaf space.
3. `d8` to `d15` preservation, then control flow or the wording.

Add each surviving mutant above as a permanent negative control.

