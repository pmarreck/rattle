# Verification Matrix, Refinement Chain & Trust Boundaries

This document maps every claim and verification boundary in `pmarreck/rattle` to its exact theorem, executable validator, negative control, and remaining trusted computing base (TCB). It addresses Codex adversarial review findings **P0-6**, **P1-3**, and **P1-6**.

---

## 1. Status of the Four Simultaneous Guarantees

The target conjunction is achieving all four properties in the **same compiler pipeline**, for the **same admitted programs**:

| # | Property | Current Status (2026-12-23) | What Is Established | Remaining Gap to Full Conjunction |
|---|---|---|---|---|
| 1 | Mechanically verified functional correctness down to executable machine bytes | **Proved end-to-end across ALL 6 hardware profiles on real compiled ELF64 (x86-64 AVX2/Scalar, ARM64 Scalar/NEON) & Darwin Mach-O 64-bit (Apple M4 Max `FEAT_SME2` + Short-SVL + NEON)** | `Validator` (`lab/validator/`, `.#checks.x86_64-linux.validator`, 217/217 decls in 2.66s) parses real serialized `MirFile` bytes into `RattleLanguage.Program` AND decodes/executes 5 real compiled binaries (`buf_xor.elf`, `slice_vertical.elf`, `simd_neon.elf`, Darwin Mach-O `simd_sme2.o`, and linked x86-64 AVX2 `simd_x64.elf`), proving `six_profile_cross_arch_binary_equivalence` across x86-64 AVX2 (`<=381` insts, `vzeroupper`), x86-64 Scalar (`<=806` insts), ARM64 Linux NEON, Apple M4 Max `FEAT_SME2` (`svl=64`, `<=182` insts), Short-SVL (`svl=32`), and Darwin NEON with **32 binary-level negative controls** (including `x64_vpxor_to_nop`, `x64_vpxor_to_vpor`, `x64_vzeroupper_to_nop`, `x64_scalar_xor_to_nop`, `x64_exec_gnu_stack`, `sme2_smstart`/`smstop`/`whilelo->nop`, `sme2_short_svl_uses_neon`, `neon_*`, `bitflip_text`, `byteflip_mir`, `x18`, `off_by_one`, `cost_N-1`). `verify-bytes.sh` verifies all 5 binaries bit-for-bit; Lean 4.33.1 (`--trust=0`) cross-checks `fill_and_xor`. | Generalize the binary validator from the 5 canonical showcase binaries to arbitrary user crates & linked Mach-O `MH_EXECUTE` directly inside `rattle build`. |
| 2 | Bit-identical deterministic results across x86-64 and ARM64 (AVX2, NEON, Apple SME2, scalar) | **Proved on modeled semantics + full-buffer differential oracle on AMD & Apple M4 Max** | `CrossArchSimd.antt` proves bytewise equality across AVX2, NEON, SME2 (SVL >= 64), and scalar paths over stepped micro-semantics with real register, predicate (`p0`), `vzeroupper` (`avx_dirty`), and `smstart`/`smstop` (`streaming`) state; `simd_full_oracle.rt` checks all 4,125 bytes (nonuniform active region + untouched prefix/suffix) across AVX2, SME2, NEON, and scalar on physical hardware. | Generalization from the restricted counted-loop SIMD subset (start=0 in the formal SIMD theorem; nonzero starts checked in emitter arithmetic/fixtures; `simd_xor_buf` is model-only and not emitted yet) to arbitrary user programs and verified translation validation of the emitters. |
| 3 | Compile-time-proved CPU and memory resource ceilings permitting safe check elimination | **Frontend `#![bounded]` + Standalone backend certificates (converging)** | Frontend `#![bounded]` checks steps, linear buffer traffic, and peak abstract space via AnTT obligations (extended to counting loops, audited `<= 64`-bit scalar `core` leaves, and decreasing direct self-recursion). Standalone emitters eliminate per-call stack guards and runtime bounds checks with exact instruction/stack/traffic bounds (including fixed 9-inst Darwin short-SVL dispatch). | Move `bounded.rt` out of the TCB via mandatory `#[total]` loop measures + ghost cost counter invariants, and unify MIR block visit counts with decoded machine block instruction/stack costs via a verified translation validator. |
| 4 | Fully reproducible builds and independently replayable verification | **Pinned Nix + Stage 1->5 self-hosting fixed point (single-host verified)** | Pinned `flake.lock`, offline Nix derivations, Stage 5 recursive equality with Stage 4, deterministic Lua/Elm/Lean/AnTT checks, and permanent `pb3b` replay script. | Independent clean unseeded rebuild on an independently provisioned third-party host with published per-target artifact hashes. |

---

## 2. Arrow-by-Arrow Refinement Chain (P0-6)

| Arrow | Input | Output | Theorem / Validator | Explicit Assumptions | Remaining Trusted Code | Negative Controls |
|---|---|---|---|---|---|---|
| 1. Source -> Compiler MIR | `.rt` source crate | Serialized `MirFile` | Rattle frontend (`//compiler/cli/rattle:rattle`) + `//tests/prover:bounded_test` | Stage 0 reference compiler bootstrap (`rattle/bootstrap/`) | Rattle parser/MIR lowering (self-hosted Stage 1->5, partially proved) | `bounded.sh` (`N` vs `N-1`, unguarded/non-monotonic loops, aliased counters, non-decreasing recursion) |
| 2. Compiler MIR -> Modeled MIR | Serialized `MirFile` | `Rules.MirToMem.MirStmt` | **GAP (open)**: manual correspondence for canonical showcase programs (`fill_and_xor_mir`, `guarded_write_mir`, `copied_loop_mir`) | Emitter admission (`dag.rt`, `bounds.rt`, `simd.rt`) matches `MirStmtSafe` / `LowerableMir` | Standalone emitter admission checks (`lab/backend/{arm64,x86_64}/{dag,bounds,simd}.rt`) | 18 MIR admission refusal fixtures + 11 emitter mutation rebuilds |
| 3. Checked MIR -> Unchecked MIR & `MemStmt` | `Rules.MirToMem.MirStmt` (`checked=true`) | `Rules.MemLoop.MemStmt` (`checked=false`) | AnTT `MirToMem.mir_stmt_sound` + `lower_mir_to_mem_refines` (exporting `cost_le : CostLe cm cr`, `mem_eq`, `peak_eq`) | `MirStmtSafe`, `LowerableMir` (non-nested `while_lt`, dead counter post-loop) | AnTT proof checker kernel (`antt`, Aeneas-verified kernel native) | `lab/determinism/rules/check` mutations: `MirIdxSafe`, `guarded_write_safe`, `fill_and_xor_mir_lowers_exact`, `oob_mir_unguarded_local_traps`, `mem_eq` |
| 4. `MemStmt` -> Flat Single-Frame Machine | `Rules.MemLoop.MemStmt` | Flat `X64State` / `A64State` (with frame, saved regs, return addr) | AnTT `X64Codegen.SingleFrame` & `Arm64Codegen.SingleFrame` (exporting `unchecked`, `checked`, `x64_single_frame_client`, `a64_single_frame_client`) | Stack budget & non-overlapping frame layout | AnTT proof checker | `SingleFrame` mutation controls on `checked`, frame layout, saved regs |
| 5. Scalar Loop -> SIMD Lowered Micro-Seq | `Rules.Simd` bytewise loop (start = 0; `simd_xor_buf` model-only) | `X64MicroInst` / `A64MicroInst` streams + `CrossArchSimd` | AnTT `X64Codegen.Simd`, `Arm64Codegen.Simd`, `CrossArchSimd` (stepped `+1`/inst over real registers `vec0`/`vec1`/`ymm0`/`ymm1`/`pred`/`streaming`/`avx_dirty`; `SVL >= 64` SME2 dispatch) | Valid capability profile (`A64Caps`, `X64Caps`), non-overflowing address arithmetic, non-streaming clean entry | AnTT proof checker | Count-preserving register/predicate/mode mutants (`alu -> nop`, `whilelo -> nop`, `dup_z1 -> nop`, `smstart <-> smstop`, `vpbroadcastb -> nop`, `vzeroupper -> nop`), `+1` `nop`-per-trip mutants, `SVL` threshold mutant (`leb 64 -> ltb 0`), dispatch mutant (`9 -> 8`) |
| 6. Modeled Insts -> Encoded Machine Words | `Arm64Codegen.Simd.encode_ext_word` | 32-bit AArch64 instruction words & `.inst` literals in `lab/backend/arm64/inst.rt` | `lab/backend/arm64/proofs/verify_words.sh` (`llvm-mc` disassembly + 28/28 paired `(A64Inst, word)` bijection against `inst.rt`) | `llvm-mc` AArch64 table accuracy | `llvm-mc` assembler & `lab/backend/arm64/inst.rt` printer for non-ext instructions | 5 valid-32-bit semantic mutations: wrong register (`w6`), wrong addr reg (`x11`), wrong op (`orr` for `eor`), emitter-only drift, paired-arm swap (`AND <-> OR` in `inst.rt`) |
| 7. Emitted Assembly -> Linked Executable | `.s` emitted by `arm64-emit` / `x86_64-emit` | Linked ELF / Mach-O binary | `lab/backend/{arm64,x86_64}/check` + `run-native` (`llvm-mc`, `ld`, `readelf`, `llvm-objdump`, `count.c`) | OS loader (`ld`/`dyld`), kernel syscall ABI | **GAP (open)**: no formal binary decoder linking `.text` bytes directly back into `X64Codegen`/`Arm64Codegen` | Full-buffer 4,125-byte `simd_full_oracle.rt` + interior-zeroing & `avx2_drop_or` mutants + `short-svl-undercount` mutant + RW `GNU_STACK` & `x18`-free checks |
| 8. Independent ISA Model Cross-Check | Canonical 16-byte `fill_and_xor` program | `x0 = 32`, 16 bytes `[7, 10, ..., 52]`, restored `x29`/`x30` | Lean 4.33.1 (`--trust=0`) `A64Test.fill_and_xor_agrees_with_antt` + `nix/lean-models.nix` grep cross-check against `MemExamples.antt` & `SingleFrame.antt` | Lean 4 kernel (`propext`, `Quot.sound` only) | Separate Lean `A64.Machine` semantics (currently covers scalar + frame/byte memory; SIMD not yet ported to Lean) | Model-disagreement mutation (`+7 -> +8`) + silent-zero unmapped-memory mutation |

---

## 3. Cold-Start vs. Warm-Entry Resource Assumptions (P1-3)

Retired-instruction bounds apply **strictly to the emitted user-space instruction stream** after process entry, **not** to OS kernel process creation, dynamic linker (`dyld`) startup, hardware interrupts, timer preemption, or wall-clock deadlines on a preemptible OS.

| Target / Mode | Entry Model (`cert` key) | Instruction Bound Scope | External Calls | Stack Accounting |
|---|---|---|---|---|
| **x86-64 Linux** (`x86_64-emit`, non-SIMD) | `direct_no_probe` | Complete cold `_start` -> `_rattle_fn_main` -> `exit_group` syscall (`start_insts = 5`) | `0` (static zero-libc ELF) | `body_max_stack + 16` |
| **x86-64 Linux** (`x86_64-emit`, SIMD Auto) | `cold_cpuid_included` | Complete cold `_start` including in-ISA `_rattle_probe_avx2` (`cpuid` + `xgetbv`, `start_insts = 31`) -> `_rattle_fn_main` -> `exit_group` | `0` (static zero-libc ELF) | `body_max_stack + 16` |
| **x86-64 Linux** (`x86_64-emit`, SIMD Scalar) | `cold_scalar_stub_included` | Complete cold `_start` + 3-inst scalar stub (`start_insts = 8`) | `0` | `body_max_stack + 16` |
| **ARM64 Linux** (`arm64-emit`, non-SME2) | `direct_no_probe` | Complete cold `_start` -> `_rattle_fn_main` -> `exit_group` (`svc`) | `0` | `body_max_stack + 16` |
| **ARM64 Darwin** (`arm64-emit`, non-SIMD or `--simd neon/scalar`) | `direct_no_probe` | `_main` entry -> `_rattle_fn_main` -> return (excludes `dyld` / `libSystem` startup) | `0` inside `_main` | `body_max_stack + 16` |
| **ARM64 Darwin** (`arm64-emit`, SIMD Auto with SME2) | `warm_memoized` (steady state) vs. `cold_probe_external` (first call) | **Warm certificate** charges 9 instructions for memoized `_main` (`_rattle_sme2_cap >= 0`) plus kernel worst-case (`dispatch_ov = 9` for short-SVL fallback, `22` for SME2 entry/exit). **Cold first call** executes 16 additional wrapper instructions in `L_sme2_probe` **plus** an external call to `libSystem`'s `_sysctlbyname("hw.optional.arm.FEAT_SME2")` whose instruction count and internal stack usage are **unbounded by the compiler certificate** and assumed provided by macOS. | 1 on cold first call (`_sysctlbyname`); 0 on warm calls | `body_max_stack + 16 + 16 (probe locals) + 64 (d8..d15 save area)` = `body_max_stack + 96` (excludes internal `_sysctlbyname` frame) |

Hardware counter qualification in `lab/backend/arm64/count.c` (`run-native`) measures steady-state warm invocations (minimum over 50 batches of 2,000 calls minus an empty-call baseline), matching the `warm_memoized` certificate.

---

## 4. Verification Matrix: CI Subset vs. Local Full Qualification vs. Hardware Harness (P1-6)

| Check / Target | Where It Runs | What It Verifies |
|---|---|---|
| `packages.x86_64-linux.antt` | Mechatron Prime CI + local | Standalone AnTT proof checker build |
| `checks.x86_64-linux.locks` | Mechatron Prime CI + local | Dependency lockfile integrity |
| `checks.x86_64-linux.hardening` | Mechatron Prime CI + local | Parser & TCB hardening controls |
| `checks.x86_64-linux.rules` | Mechatron Prime CI + local | `Rules` AnTT library (`Expr`, `Stmt`, `Dag`, `Agree`, `Cost`, `Machine`, `MemLoop`, `MirToMem`, `Simd`) + 25 semantic mutations |
| `checks.x86_64-linux.arm64-codegen` | Mechatron Prime CI + local | `Arm64Codegen` AnTT proofs (`Simd`, `SingleFrame`, `MemLoop`, `MemExamples`, `Lower`) + `verify_words.sh` (`llvm-mc` + `inst.rt` bijection + 4 valid-32-bit mutations) + SVL/dispatch/nop mutations |
| `checks.x86_64-linux.x64-codegen` | Mechatron Prime CI + local | `X64Codegen` AnTT proofs (`Simd`, `CrossArchSimd`, `SingleFrame`, `MemLoop`, `Lower`) + nop/SingleFrame mutations |
| `checks.x86_64-linux.domain`, `.effects`, `.schedules`, `.codec` | Mechatron Prime CI + local | Domain model, effect algebra, schedule algebra, and Lua 5.4 PrintableBinary 65,536-pair SHA-256 check |
| `checks.x86_64-linux.site-elm` | Mechatron Prime CI + local + Pages | Elm compilation, `elm-format --validate`, `elm-test-rs`, `elm-review` (0 errors) |
| `checks.x86_64-linux.lean-models` | Mechatron Prime CI + local | Lean 4.33.1 (`--trust=0`) `Wasm` + `A64` hardened models, 16-byte canonical `fill_and_xor` AnTT cross-check + 2 mutations |
| `./test` (`x86_64-linux`) | Local full qualification (offline; >30m CI cap) | Full Stage 1->5 self-hosting fixed point (`stage4 == stage5`), `arm64-emit`, `x86_64-emit` (incl. `simd_full_oracle.rt` & all emitter mutation rebuilds), `lab/verdict`, `growth`, `dev-policy`, `suite` |
| `bazel test --jobs=4 //tests/prover:bounded_test //tests/prover:contract_strength_test` | Local compiler qualification (`rattle/`) | Frontend `#![bounded]` contract & theorem suite (now including certified counting loops, `core` slice/int leaves, decreasing direct self-recursion, and `N` vs `N-1` / soundness negative controls) |
| `bash lab/codec/printable_binary/check.sh` | Local compiler qualification (needs `rattle`) | Proved `pb3b` crate build (`roundtrip_256`, `encode_byte_injective`, `decode_one_prefix`, arbitrary-length `roundtrip_list` induction, `encode_list_injective`, truncation/invalid rejection, 54 `#![bounded]` functions incl. streaming `encode_slice` with exact `O(1)` stack space `512`, `300*len+28` steps, `4*len` mem_bytes) + runtime exit 0 + 4 MFIC negative controls (spec corruption, `O(1)->O(n)` stack-space refusal, `O(1)` steps lie, `0` mem_bytes lie) |
| `bash lab/codec/zlib/check.sh` | Local compiler qualification (needs `rattle`) | Proved `zlib_bounded` crate (`#![total]` + `#![bounded]` on all 5 library fns: `is_zlib_header`, RFC 1950 `adler32`, RFC 1952 nested-loop `crc32`, fused single-pass `zlib_compress_stored` & `zlib_decompress_stored`, all `O(1)` constant stack space + exact `O(n)` steps & memory traffic) + `"Wikipedia"`/`"123456789"` native vectors + 5 MFIC negative controls |
| `bash lab/backend/arm64/run-native m4max` + `./test` on `aarch64-darwin` | Physical Apple M4 Max (`FEAT_SME2`) | Native Mach-O execution of all fixtures including 4,125-byte `simd_full_oracle.rt` (SME2/NEON/scalar bit-identity) + `count.c` hardware retired-instruction counters + native AnTT replay |

---

## 5. Complete Inventory of `--unproved` Invocations (P1-6)

Every `--unproved` flag in the repository falls into one of three categories; **none** silently skips proof checking on an advertised proved user artifact:

| Location | Command | Category | Justification / TCB Role |
|---|---|---|---|
| `rattle/bootstrap/steps.sh:141,236` & `rattle/bootstrap/recheck/listing.sh:24` | `stage0.sh --unproved` / `rattle link --unproved` | **Compiler bootstrap construction** | Links Stage 0->5 compiler binaries from object files whose crate theorems are checked separately during bootstrap stages; linking itself is currently outside the proved kernel. |
| `lab/determinism/mir/build:20`, `lab/backend/arm64/build:18`, `lab/backend/x86_64/build:23`, `lab/determinism/native-byte/capture:14` | `rattle link --unproved` | **Standalone lab tool construction** | Compiles and links the standalone `filter`, `arm64-emit`, `x86_64-emit`, and `plain` helper binaries. These emitters are currently trusted/differentially tested tools (not yet formally extracted or translation-validated). |
| `lab/backend/arm64/check:61,63`, `lab/backend/x86_64/check:54,56,310`, `lab/determinism/mir/compile:23`, `lab/determinism/mir/choice-check:18`, `lab/determinism/native-byte/capture:32,36,37` | `filter compile --unproved` / `rattle build --unproved` | **Differential reference oracle & emitter mutant rebuilds** | Builds unproved baseline reference ELFs for runtime exit-code comparison and rebuilds intentionally mutated emitters for negative-control testing. |

---

## 6. Metrics Glossary (Avoiding Category Errors)

- **MIR abstract steps (`steps` in `#![bounded]` vs. `MirToMem`)**: Two distinct abstract metrics exist today. Frontend `bounded.rt` charges each MIR statement/operation; `Rules.MirToMem` charges one step per loop header/body evaluation. No single theorem relates these two metrics yet (planned via block-visit translation validation).
- **Retired target instructions (`x64_max_insts`, `arm64_max_insts`, `arm64_neon_max_insts`, `arm64_sme2_max_insts`)**: ISA-level retired instruction upper bound for a specific architecture and SIMD path. Not equal to CPU cycles or wall-clock latency.
- **Linear buffer traffic (`mem_bytes`)**: Explicit buffer/slice byte loads + stores executed. Does **not** include stack frame slot `ldr`/`str` accesses or SIMD callee-saved register spills (`d8..d15`); those belong to frame traffic (`frame_bytes` in the planned split).
- **Peak transient space (`space` / `peak_mem` / `entry_max_stack`)**: Worst-case live frame/local byte footprint across the call DAG (or `entry_max_stack` for standalone binaries). Distinct from whole-process OS RSS or external library stack frames. Note: `SingleFrame.max_scratch` tracks only temporary-slot + loop-counter scratch depth (`24` / `32` bytes), excluding locals, saved frame pointers, and linear buffers — it is NOT a complete stack-guard justification on its own.
