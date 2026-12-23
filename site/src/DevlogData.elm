module DevlogData exposing
    ( allDays
    , findDay
    , findProofLayer
    )

{-| Ground-truth chronological Show-and-Tell devlog data and Proof Pyramid architecture specs.
Every commit hash, declaration count, and MFIC boundary below matches verified repository runs.
-}

import Model exposing (DayEntry, ProofLayer, ProofLayerId(..))


allDays : List DayEntry
allDays =
    [ dayTwo
    , dayOne
    ]


findDay : Int -> DayEntry
findDay num =
    allDays
        |> List.filter (\entry -> entry.dayNumber == num)
        |> List.head
        |> Maybe.withDefault dayTwo


dayTwo : DayEntry
dayTwo =
    { dayNumber = 2
    , dateLabel = "2026-12-23"
    , headline = "Day 2 — Closing the MIR/SingleFrame Refinement Gaps, Lean 4.33.1 Models & 12x Faster Stage 1->5"
    , intro = "We put the fork under adversarial pressure: closed every refinement hole flagged in an Opus 5.6 audit (connecting MIR directly to linear memory and proving unified flat stack-frame layouts on both x86-64 and ARM64), dogfooded a brand-new 256-byte codec from scratch to expose real compiler bugs, added pure-Nix Lean 4.33.1 wasm32 and AArch64 reference models, and cut full Stage 1->5 self-hosted verification from ~7.5h to ~2h."
    , highlights =
        [ { commit = "a9c1f59f5"
          , badge = "Refinement Closed"
          , title = "MirToMem + Unified Single-Frame Flat ByteMem Proofs (x86-64 & ARM64)"
          , summary = "Closed all five refinement gaps (C-1/H-2/H-3/H-4/M-1) surfaced by an adversarial audit: proved direct lowering from compiler MIR WithStorage/Loop statements to MemLoop (MirToMem.antt, 54 decls) and unified stack buffers, 8-byte LE locals, and caller saved-frame slots inside one flat ByteMem on both x86-64 (59 decls) and ARM64 (61 decls)."
          , proofDetail = "Replaced fixed-size scratch assumptions with a dynamic non-vacuous max_scratch high-water mark (exact 32 B on x86-64, 24 B on ARM64) and honest 15-instruction/trip emitted x86-64 loop accounting — proving OOB writes cannot clobber locals or saved return addresses."
          , controlNote = "All 4 Nix proof checks (rules, x64-codegen, arm64-codegen, hardening) pass with 14 new semantic mutation controls rejected — including OOB-into-frame writes and tightened scratch bounds."
          }
        , { commit = "7896e7676"
          , badge = "Dogfooding + UX"
          , title = "PrintableBinary Codec Dogfood, Per-Callee Cost Diagnostics & --weak-contracts"
          , summary = "Gave a fresh LLM a standalone spec for a 256-byte PrintableBinary codec with zero prior context. It proved the full codec in Rattle and uncovered two real compiler bugs (generic struct array layouts and --trial --only on #![bounded] crates), both fixed immediately."
          , proofDetail = "Upgraded failed #![bounded] diagnostics to print per-callee symbolic cost breakdowns alongside verbatim AnTT counterexamples, and wired --weak-contracts to flag vacuous or redundant preconditions before code ships."
          , controlNote = "33/33 tight N / N-1 MFIC controls in bounded.sh plus contract_strength_test verified in Bazel and full Stage 1->5 Nix."
          }
        , { commit = "7800668da"
          , badge = "Lean 4.33.1 + WASM"
          , title = "Pure Offline Nix Lean 4.33.1 wasm32 & Fail-Closed AArch64 Reference Models"
          , summary = "Built zero-dependency Lean 4.33.1 operational semantics for wasm32 (3,184 lines, zero Python, zero network) and hardened AArch64 (fail-closed unmapped LDR/LDRB, strict 16-byte SP alignment fault, Darwin x18 prohibition, STP/LDP) as an independent cross-check alongside AnTT."
          , proofDetail = "Both models compile with --trust=0 and #print axioms restricted strictly to [propext, Quot.sound] — zero sorry, zero unsafe, zero custom axioms — plus a 4-byte fill_and_xor witness agreeing with AnTT."
          , controlNote = "Automated mutation check rejects a silent-zero unmapped-read patch in the AArch64 model; wired into checks.x86_64-linux.test and Mechatron Prime CI."
          }
        , { commit = "077adf999"
          , badge = "Stage 1->5 Speed"
          , title = "Memory-Guarded Parallel Stage 1->5 Fixed-Point Bootstrap (~12x Faster MIR)"
          , summary = "Replaced the hardcoded 2-job bottleneck in the 5-stage compiler bootstrap with dynamic NIX_BUILD_CORES capped by MemAvailable / 2.5 GiB, keeping the entire unseeded Stage 1->5 self-hosting fixed point bit-identical while slashing turnaround time."
          , proofDetail = "All 29 Nix derivations build cleanly from scratch on x86-64 Linux (Stage 4 == Stage 5 bit-identical) and all 11 native derivations pass --rebuild on physical Apple M4 Max macOS in 12m08s."
          , controlNote = "Stage 1 MIR compilation (2,680 batches) dropped from ~3h to ~15m; full unseeded Stage 1->5 ./test dropped from ~7.5h to ~2h with zero OOMs."
          }
        ]
    }


dayOne : DayEntry
dayOne =
    { dayNumber = 1
    , dateLabel = "2026-12-22"
    , headline = "Day 1 — From Bare Bootstrap to Native #![bounded], Cross-Arch SIMD, and Live antt.wasm"
    , intro = "Foundation day: native compile-time CPU/memory complexity contracts in Rattle, compiler-emitted x86-64 AVX2 and ARM64 NEON/SME2 backends with zero runtime stack/bounds guards, hardened AnTT/parser TCB, pure Nix flakes (zero Python, zero Docker), and full AnTT running live in WebAssembly."
    , highlights =
        [ { commit = "e16aa28b5"
          , badge = "Language + Prover"
          , title = "Native #![bounded] & cost { steps, mem_bytes, space } Frontend"
          , summary = "Rattle upstream explicitly notes that #[total] proves neither CPU nor memory complexity: an O(n^2) regression or OOM still passes. We added crate-level opt-in #![bounded] and function-level cost { steps, mem_bytes, space } directly to the compiler frontend (parser with verified AnTT grammar proofs, resolver, statements, and MIR cost extraction)."
          , proofDetail = "Compositional bounds check via AnTT (with synthesized concrete counterexamples when a bound fails), strict fail-closed rejection on unannotated calls and async Resume, and exact Cost monoid algebra (additive steps/mem_bytes, max transient space)."
          , controlNote = "30/30 positive & negative MFIC controls in bounded.sh — including tight N / N-1 boundaries on every dimension: steps (7 ok / 6 fail), mem_bytes (8 ok / 7 fail), space (96 ok / 95 fail)."
          }
        , { commit = "00d42826a"
          , badge = "Cross-Arch SIMD"
          , title = "Compiler-Emitted x86-64 AVX2 + ARM64 NEON & Apple M4 Max SME2"
          , summary = "Moved away from hand-assembled examples to modular MIR-to-machine emitters (x86_64-emit & arm64-emit) emitting standalone zero-libc ELF and macOS Mach-O executables with zero per-call stack guards and 100% bounds-check elimination on admitted loops."
          , proofDetail = "Parametric AnTT proofs (Rules.Simd, X64Codegen, Arm64Codegen, CrossArchSimd) prove identical observable bytes across x86-64 (4 KiB pages, AVX2 + CPUID/XGETBV fallback) and Apple Silicon M4 Max (16 KiB pages, NEON + FEAT_SME2 SVL=64B streaming vector loops)."
          , controlNote = "Qualified on physical AMD Zen 2/Zen 4 and Apple M4 Max (proc_pid_rusage instruction counts); 43/43 strict semantic negative proofs + 9 rebuilt emitter-mutation controls caught."
          }
        , { commit = "3662585a8"
          , badge = "TCB Hardening"
          , title = "Modulovalue Parser Fixes, AnTT Deserializer Hardening & Spec-Vacuity Gate"
          , summary = "Before trusting new frontend features, we hardened both Rattle's parser and AnTT's binary/JSON/scope TCB against publicly disclosed bugs: all three Modulovalue verified-parser defects, #1140 literal patterns, LEB128 wraparound across all 7 decoders, duplicate singleton --@ headers, JSON u32 truncation, E172 dual fixities, and E291 unreadable paths."
          , proofDetail = "Added an automated spec-vacuity gate rejecting contradictory preconditions (x < 2 and 5 <= x) and poisoned axioms/Unicode trojans across all fork AnTT trees."
          , controlNote = "13/13 new cargo regression suites + 13/13 Nix hardening controls + full Stage 1->5 x86-64 Linux and native M4 Max macOS ./test passes."
          }
        , { commit = "7d1c653db"
          , badge = "WASM + Pure Nix"
          , title = "Full antt.wasm & antt-core.wasm Built 100% Offline in Nix Flake"
          , summary = "Compiled the full AnTT elaborator, parser, typechecker, and fast judge kernel (antt.wasm, 17 MiB gzipped) plus standalone antt-core.wasm (1.7 MiB gzipped) to wasm32-wasip1 via pure offline Nix with -Z build-std=std,panic_unwind and standard Wasm Exception Handling."
          , proofDetail = "No Emscripten, no Python, no Docker, no npm bundler: a zero-dependency in-memory WASI preview1 Web Worker compiles antt.wasm in ~110 ms in V8 and verifies cubical proofs live in the Playground tab."
          , controlNote = "5/5 Wasmtime MFIC controls pass (default 256 MiB arena, compact 262k-node browser arena, antt print -> antt-core recheck, false proof TypeMismatch, and tampered-core IndexMismatch)."
          }
        ]
    }


proofLayers : List ProofLayer
proofLayers =
    [ { id = FrontendLayer
      , title = "1. Rattle Frontend (#![bounded] & cost clauses)"
      , subtitle = "Parser grammar proofs + MIR cost extraction"
      , status = "Implemented & Stage 1->5 Bootstrapped"
      , metrics =
            [ ( "MFIC Controls", "33/33 pass (tight N vs N-1)" )
            , ( "Diagnostics", "Per-callee breakdown + counterexample" )
            , ( "Dogfooded", "256-byte PrintableBinary codec" )
            ]
      , explanation = "Functions in #![bounded] crates declare concrete parametric upper bounds (which imply Big-O without constant-factor gaming). The prover extracts symbolic MIR cost expressions and asks AnTT to prove them — emitting per-callee breakdowns and verbatim counterexamples when violated."
      , honestGap = "Certified counting-loop iteration bounds and decreasing self-recursion in bounded.rt are the active next milestone so loop-heavy crates like printable_binary and zlib prove natively under #![bounded]."
      }
    , { id = MirLayer
      , title = "2. MIR Semantics & Refinement (Rules + MirToMem)"
      , subtitle = "Rules.Agree + Rules.Cost + Rules.MemLoop + MirToMem"
      , status = "Proved in AnTT (54 MirToMem decls, 0 holes)"
      , metrics =
            [ ( "Memory Model", "WASM-style linear view + proven offsets" )
            , ( "Refinement", "MIR WithStorage/Loop -> MemLoop exact" )
            , ( "Cost Algebra", "(steps+, mem_bytes+, space max)" )
            ]
      , explanation = "Admitted MIR programs operate over linear byte views with proven offsets and static call-DAG depth bounds. MirToMem.antt directly proves that MIR WithStorage, guarded bounds checks, copy-propagated locals, and counted while-loops refine Rules.MemLoop with identical output bytes."
      , honestGap = "General heap allocation, trait objects, and concurrent threads remain outside the admitted deterministic subset and are explicitly rejected fail-closed."
      }
    , { id = X64Layer
      , title = "3a. x86-64 Linux ELF Backend (X64Codegen + SingleFrame)"
      , subtitle = "AVX2 + scalar tail, %r15-free, flat ByteMem"
      , status = "326 AnTT decls admitted · Zen 2 & Zen 4 verified"
      , metrics =
            [ ( "AnTT Proofs", "326 decls (incl. 59 SingleFrame), 0 holes" )
            , ( "Frame Bound", "Dynamic max_scratch = 32 B exact" )
            , ( "Runtime Guards", "0 %r15 stack guards, 100% BCE" )
            ]
      , explanation = "Emits standalone zero-libc Linux ELF binaries with explicit RW non-executable stack. SingleFrame.antt unifies stack buffers, 8-byte LE locals, and caller saved %rbp/return slots into one flat ByteMem, proving no loop write can corrupt frame metadata."
      , honestGap = "Assembly text formatting, llvm-mc, ld, and Linux exit_group remain in the TCB; the .rt emitter is verified by differential execution and emitter-mutation controls rather than extracted directly from AnTT."
      }
    , { id = Arm64Layer
      , title = "3b. ARM64 ELF & Apple Silicon Mach-O (Arm64Codegen + SingleFrame)"
      , subtitle = "x18-free, NEON + Apple M4 Max FEAT_SME2 (SVL=64B)"
      , status = "Qualified natively on physical Apple M4 Max"
      , metrics =
            [ ( "Cross-Arch Thm", "CrossArch + CrossArchMem + CrossArchSimd" )
            , ( "Frame Bound", "61 SingleFrame decls · max_scratch = 24 B" )
            , ( "Page Sizes", "Proved across 4 KiB x86 vs 16 KiB M4" )
            ]
      , explanation = "Pairs a clean x18-free AArch64 backend with unified SingleFrame flat ByteMem proofs and CrossArch equivalence theorems showing x86-64 and ARM64 binaries compute identical output bytes across differing page sizes and vector widths."
      , honestGap = "Wired as a standalone compiler tool (arm64-emit); direct `rattle build --target arm64-macos` CLI driver plumbing is a subsequent PLAN.md item."
      }
    , { id = KernelLayer
      , title = "4. Hardened AnTT Kernel, Lean 4.33.1 Models & Pure Nix"
      , subtitle = "Native Linux/macOS + wasm32-wasip1 · Zero Python, Zero Docker"
      , status = "Live in this browser via antt.wasm!"
      , metrics =
            [ ( "WASM Binary", "antt.wasm 17 MiB gz · 110 ms V8 compile" )
            , ( "Lean 4.33.1", "wasm32 + fail-closed A64 (--trust=0)" )
            , ( "Reproducibility", "Single flake.lock · Stage 1->5 exact" )
            ]
      , explanation = "Every claim is mechanically checked by AnTT and cross-checked against zero-dependency Lean 4.33.1 wasm32 and AArch64 models inside pure offline Nix derivations. The same AnTT Rust workspace compiles to wasm32-wasip1 so anyone can verify proofs live in the browser."
      , honestGap = "Honest TCB disclosure: the browser WASM build runs the fast `antt-judge` kernel; the slower Aeneas-verified `proved` kernel stays fail-closed on wasm32 and runs natively on Linux/macOS."
      }
    ]


findProofLayer : ProofLayerId -> ProofLayer
findProofLayer target =
    proofLayers
        |> List.filter (\layer -> layer.id == target)
        |> List.head
        |> Maybe.withDefault
            { id = FrontendLayer
            , title = "Frontend"
            , subtitle = ""
            , status = ""
            , metrics = []
            , explanation = ""
            , honestGap = ""
            }
