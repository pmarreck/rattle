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
    [ dayOne
    ]


findDay : Int -> DayEntry
findDay num =
    allDays
        |> List.filter (\entry -> entry.dayNumber == num)
        |> List.head
        |> Maybe.withDefault dayOne


dayOne : DayEntry
dayOne =
    { dayNumber = 1
    , dateLabel = "2026-12-22"
    , headline = "Day 1 — From Bare Bootstrap to Native #![bounded], Cross-Arch SIMD, and Live antt.wasm"
    , intro = "Senior-developer summary of everything proven, measured, and hardened so far in this Rattle fork: native compile-time CPU/memory complexity contracts, compiler-emitted x86-64 AVX2 and ARM64 NEON/SME2 backends with zero runtime stack/bounds guards, hardened AnTT/parser TCB, pure Nix flakes (zero Python, zero Docker), and full AnTT running live in WebAssembly."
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
            [ ( "MFIC Controls", "30/30 pass (tight N vs N-1)" )
            , ( "Dimensions", "steps, mem_bytes, space" )
            , ( "Compat Model", "Crate-level opt-in #![bounded]" )
            ]
      , explanation = "Functions in #![bounded] crates declare concrete parametric upper bounds (which imply Big-O without constant-factor gaming). The prover extracts symbolic MIR cost expressions and asks AnTT to prove them — emitting concrete counterexamples when violated."
      , honestGap = "Certified loop iteration bounds and decreasing recursion variants are next on PLAN.md so loop-heavy crates like printable_binary and zlib can adopt #![bounded]."
      }
    , { id = MirLayer
      , title = "2. MIR Determinism, Cost Monoid & Linear Byte Views"
      , subtitle = "Rules.Agree + Rules.Cost + Rules.MemLoop + Rules.Simd"
      , status = "Proved in AnTT (0 holes, 0 axioms)"
      , metrics =
            [ ( "Memory Model", "WASM-style linear view + proven offsets" )
            , ( "Call DAGs", "Compile-time static stack upper bounds" )
            , ( "Cost Algebra", "(steps+, mem_bytes+, space max)" )
            ]
      , explanation = "Instead of exposing raw pointers and ambient nondeterminism, admitted MIR programs operate over linear byte views with proven offsets and static call-DAG depth bounds — proving two runs with identical inputs yield bit-identical outputs."
      , honestGap = "Closing the remaining refinement bridge directly from compiler MIR WithStorage/Loop statements to the MemStmt IR (and unified single-frame byte layout) is tracked explicitly in PLAN.md."
      }
    , { id = X64Layer
      , title = "3a. x86-64 Linux ELF Backend (x86_64-emit & X64Codegen)"
      , subtitle = "AVX2 + scalar tail, %r15-free, 100% BCE"
      , status = "249 AnTT decls admitted · Zen 2 & Zen 4 verified"
      , metrics =
            [ ( "AnTT Proofs", "249 decls, 0 holes, 43 neg controls" )
            , ( "Runtime Guards", "0 %r15 stack guards, 0 OOB checks" )
            , ( "SIMD Dispatch", "CPUID/XGETBV -> AVX2 or scalar tail" )
            ]
      , explanation = "Emits standalone zero-libc Linux ELF binaries with explicit RW non-executable stack. Compile-time stack and array bounds proofs eliminate baseline %r15 stack probes and per-element bounds checks."
      , honestGap = "Assembly text formatting, llvm-mc, ld, and Linux exit_group remain in the TCB; the .rt emitter is verified by differential execution and 9 emitter-mutation controls rather than extracted from AnTT."
      }
    , { id = Arm64Layer
      , title = "3b. ARM64 ELF & Apple Silicon Mach-O (arm64-emit & Arm64Codegen)"
      , subtitle = "x18-free, NEON + Apple M4 Max FEAT_SME2 (SVL=64B)"
      , status = "Qualified natively on physical Apple M4 Max"
      , metrics =
            [ ( "Cross-Arch Thm", "CrossArch + CrossArchMem + CrossArchSimd" )
            , ( "Apple M4 Max", "FEAT_SME2 SVL=64B + proc_pid_rusage" )
            , ( "Page Sizes", "Proved across 4 KiB x86 vs 16 KiB M4" )
            ]
      , explanation = "Pairs a clean x18-free AArch64 backend with CrossArch equivalence theorems proving that x86-64 and ARM64 binaries compute identical output bytes across differing page sizes and vector widths."
      , honestGap = "Wired as a standalone compiler tool (arm64-emit); direct `rattle build --target arm64-macos` CLI driver plumbing is a subsequent PLAN.md item."
      }
    , { id = KernelLayer
      , title = "4. Hardened AnTT Proof Checker & Pure Nix Infrastructure"
      , subtitle = "Native Linux/macOS + wasm32-wasip1 · Zero Python, Zero Docker"
      , status = "Live in this browser via antt.wasm!"
      , metrics =
            [ ( "WASM Binary", "antt.wasm 17 MiB gz · 110 ms V8 compile" )
            , ( "Reproducibility", "Single flake.lock across x86_64 & arm64" )
            , ( "TCB Hardening", "LEB128, headers, E172, E291, vacuity" )
            ]
      , explanation = "Every claim is mechanically checked by AnTT inside pure offline Nix derivations. The same Rust workspace compiles to wasm32-wasip1 so anyone can verify proofs directly in a browser tab with zero server backend."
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
