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
    [ dayThree
    , dayTwo
    , dayOne
    ]


findDay : Int -> DayEntry
findDay num =
    allDays
        |> List.filter (\entry -> entry.dayNumber == num)
        |> List.head
        |> Maybe.withDefault dayThree


dayThree : DayEntry
dayThree =
    { dayNumber = 3
    , dateLabel = "2026-12-24"
    , headline = "Day 3 — Single-Source 4-Guarantee Conjunction, 6-Profile Binary Validator, Silicon Oracle & Bounded zlib"
    , intro = "We reached our first single-source Simultaneous Four-Guarantee Conjunction (lab/validator/conjunction/): one #![total] + #![bounded] Rattle source compiles to byte-identical serialized MIR and real x86-64 AVX2, ARM64 NEON, and Apple M4 Max FEAT_SME2 binaries decoded directly inside AnTT (zero trust in emitters/assembler/linker), cross-checked per-instruction on physical AMD and Apple M4 Max silicon, alongside #![bounded] O(1)-stack zlib and pb3b stream induction."
    , highlights =
        [ { commit = "bounded_v2"
          , badge = "Compiler Stage 1->5"
          , title = "Self-Hosted #![bounded] Frontend Upgrade: Guarded Variable-Stride Loops, &mut [T].len(), and Slice-Copy Callee Costs"
          , summary = "Upgraded rattle/compiler/proving/prover/src/bounded.rt and verified it through the full Stage 1->5 self-hosting fixed point (stage4 == stage5): added path-sensitive guarded variable-stride loop certification (Mode::Strict add/sub with non-aliased >= 1 guards and unsigned widening casts), &mut [T].len() reborrow tracking, and slice-param copy propagation into parametric callee cost clauses."
          , proofDetail = "All 23 positive groups and 43 MFIC negative controls in rattle/tests/prover/bounded.sh pass directly against the freshly self-hosted Stage 5 rattle compiler — unlocking natural variable-stride decoders, mutable-slice length bounds, and modular slice-taking bounded helpers."
          , controlNote = "4 new MFIC negative controls (N40-N43) refuse unguarded variable-stride loops, wrapping variable-stride loops (wrapping_add(step)), Opus-style stall-branch loops (if k > 0 { k -= 1 } else { pos += 1 }), and lying cost mem_bytes { 0 } on &mut [u8].len() loops."
          }
        , { commit = "e8b6dae20"
          , badge = "Codex Vertical Conjunction"
          , title = "Complete 77-Byte Multi-Op Conjunction + Real Linked Darwin MH_EXECUTE (W^X, LC_MAIN, 39 Binary Mutations)"
          , summary = "Closed every clause of the Codex vertical milestone (lab/validator/conjunction_77/): one #![total] + #![bounded] Rattle source (non-vector-multiple 77B nonuniform buffer, nonzero-start XOR composed with nonzero-start ADD forcing vector loops + scalar/predicated tails on AVX2, NEON, and Apple SME2) compiles to byte-identical MIR (3bf0cc19...) and 3 real linked executables — including a real 50,096B Apple M4 Max linked MH_EXECUTE decoded directly inside AnTT (removing even Apple's ld64 linker from the TCB)."
          , proofDetail = "conj77_six_profile_full_buffer_equivalence verifies all 77 nonuniform bytes + 2 guard bytes across 5 runtime (k1, k2) pairs and all 6 linked profiles (2,370 byte obligations), plus W^X across all 5 Mach-O segments, LC_MAIN entryoff == text_off, closed-world __TEXT,__stubs bl targets, 10/10 BCE, and live exit = 171 on AMD x86-64 AVX2 and Apple M4 Max FEAT_SME2."
          , controlNote = "39/39 binary-level MFIC negative controls in lab/validator/check (incl. Mach-O __DATA RWX initprot=7, LC_MAIN entryoff+4, SME2 add->eor/smstart->nop, AVX2 vpaddb->vpxor, scalar addq->xorq, NEON add->eor) + tight frontend N-1 steps=3589 and false exit=172 refusals."
          }
        , { commit = "a9942c1ca"
          , badge = "64B Baseline Conjunction"
          , title = "Single-Source Simultaneous Four-Guarantee Conjunction (Frontend #![bounded] -> 6-Profile Binary Equivalence -> Silicon)"
          , summary = "Built lab/validator/conjunction/: a single #![total] + #![bounded] Rattle program proving exact per-byte XOR functional correctness (ensures { result == 73 }) and tight resource ceilings (steps <= 1350, mem_bytes <= 260, space <= 512), compiling via contract erasure to the exact byte-for-byte serialized MirFile (sha256: 1d5e718b...) and three native binaries proved equivalent across all 6 hardware profiles inside AnTT."
          , proofDetail = "replay.sh --m4max replays the full chain in one command: rattle contracts + rattle theorem -> N-1 mem_bytes=259 and exact_exit=74 negative controls -> byte-identical MIR & ELF64/Mach-O binaries -> offline Nix Validator (217/217 decls, 32/32 binary mutations) -> native execution on physical AMD x86-64 AVX2 (exit 73) and Apple M4 Max FEAT_SME2 (exit 73)."
          , controlNote = "Tight frontend negative controls (mem_bytes=259 refused by AnTT; false postcondition result==74 refused by AnTT) compose directly with all 32 binary-level ELF64/Mach-O/SIMD mutations in lab/validator/."
          }
        , { commit = "b7330396b"
          , badge = "Silicon Micro-Oracle"
          , title = "Per-Instruction Hardware Silicon Micro-Oracle on Physical AMD x86-64 & Apple M4 Max FEAT_SME2"
          , summary = "Built lab/backend/isa-oracle/ (strictly outside pure Nix CI) executing the exact .byte AVX2/scalar encodings from X64Decode.antt on physical AMD x86-64 and all 28 exact .inst 32-bit NEON + Apple M4 Max FEAT_SME2 encodings from A64Decode.antt/Simd.antt on physical Apple M4 Max silicon."
          , proofDetail = "Validates bit-for-bit output against scalar reference across 6 nonuniform edge-case keys, partial whilelo streaming predicates (lengths 1..79 across svl=64), and untouched guard bytes before/after active slices."
          , controlNote = "3/3 valid-instruction silicon negative controls caught directly on physical CPUs: AVX2 vpxor->vpor, x86-64 scalar xor->or, and ARM64 NEON/SME2 eor->orr."
          }
        , { commit = "0d5043ecf"
          , badge = "6-Profile Binary Validator"
          , title = "AnTT Binary Translation Validator (Stages 1-4): x86-64 AVX2 == ARM64 NEON == Apple M4 Max SME2"
          , summary = "Built lab/validator/ (217/217 AnTT declarations checked in 2.68 s) parsing real serialized MirFile binaries into RattleLanguage.Program AND decoding 5 real compiled binaries (buf_xor.elf, slice_vertical.elf, simd_neon.elf, Darwin Mach-O simd_sme2.o, and linked x86-64 AVX2 simd_x64.elf) directly inside AnTT — leaving x86_64-emit, arm64-emit, llvm-mc, and ld.lld completely untrusted."
          , proofDetail = "six_profile_cross_arch_binary_equivalence proves bit-identical exit code (73), exact linear buffer traffic (194 B <= 196 B cert), and all 8 guarded nonuniform 66-byte runtime keys across x86-64 AVX2 (<= 381 insts, cpuid/xgetbv, vzeroupper), x86-64 Scalar (<= 806 insts), ARM64 Linux NEON (<= 285 insts), Apple M4 Max FEAT_SME2 (svl=64, <= 182 insts, smstart/smstop), Short-SVL fallback (svl=32 -> NEON), and Darwin NEON."
          , controlNote = "32/32 binary-level MFIC mutations caught at their exact named theorems (including x64_vpxor_to_nop, x64_vzeroupper_to_nop, sme2_smstart_to_nop, sme2_smstop_to_nop, sme2_whilelo_to_nop, sme2_short_svl_uses_neon, neon_alu_to_nop, bitflip_text, byteflip_mir, x18, exec_gnu_stack, and N-1 cost ceilings) + bit-for-bit verify-bytes.sh on all 5 binaries."
          }
        , { commit = "86e730b76"
          , badge = "Bounded zlib + LZ77"
          , title = "100% #![total] + #![bounded] RFC 1950/1951/1952 zlib + Fixed-Huffman LZ77 Decompressor (Zip-Bomb Proof, O(1) Stack)"
          , summary = "Upstream rattle/examples/zlib/README.md notes that while #![total] proves termination, 'the only way for them to fail is to run out of heap or stack memory.' lab/codec/zlib/ closes that gap across 13 bounded functions: is_zlib_header, RFC 1950 adler32, RFC 1952 crc32, stored-block compress/decompress, AND real RFC 1951 Fixed-Huffman + overlapping LZ77 decompression (zlib_decompress_fixed)."
          , proofDetail = "Simultaneously proves #![total] termination, RFC functional equivalence, O(1) constant stack space (128-1216 B), zero heap allocation, and O(max_out) zip-bomb-proof CPU/memory ceilings — verified live on real libz.so-compressed streams (Wikipedia, Hello Rattle LZ77 30B->23B, and 20x A RLE 20B->11B) plus 20B->10B zip-bomb overflow rejection."
          , controlNote = "7/7 MFIC negative controls in lab/codec/zlib/check.sh: Adler-32 modulus 65521->65520, CRC-32 poly, O(1)->O(n) recursion space refusal (rem=1), constant steps lies on adler32 and zlib_decompress_fixed (max_out=1), zero mem_bytes lie, and undersized frame space lie."
          }
        , { commit = "1f3f7af42"
          , badge = "Stream Induction + Bounded"
          , title = "pb3b Prefix-Free Arbitrary-Length Stream Induction + 55/55 #![bounded] Library Fns (encode_slice & decode_slice)"
          , summary = "Upgraded lab/codec/printable_binary/ (pb3b) from single-byte proofs to universal arbitrary-length stream theorems and proved ALL 55 library functions under #![total] + #![bounded] (ZERO #[unbounded] library functions — including BOTH streaming encode_slice AND streaming decode_slice)."
          , proofDetail = "Proved decode_one_prefix across all 256 bytes and any trailing byte stream rest, arbitrary-length structural induction roundtrip_list, global stream injectivity encode_list_injective, 5 truncation/invalid-byte rejection theorems, plus exact O(1)-space bounds on encode_slice (512 B stack, 300*len+28 steps, 4*len mem_bytes) and decode_slice (784 B stack, 1110*len+75 steps, 4*len mem_bytes)."
          , controlNote = "6/6 MFIC negative controls in lab/codec/printable_binary/check.sh: spec corruption, O(1)->O(n) recursion under cost space { 512 } (AnTT counterexample 600 <= 512 at rem = 1), plus O(1) steps and 0 mem_bytes lies on BOTH encode_slice and decode_slice."
          }
        ]
    }


dayTwo : DayEntry
dayTwo =
    { dayNumber = 2
    , dateLabel = "2026-12-23"
    , headline = "Day 2 — MIR/SingleFrame Refinement, Lean 4.33.1 Models & 12x Faster Stage 1 MIR (3.75x Stage 1->5)"
    , intro = "We put the fork under adversarial pressure: closed MIR-to-MemLoop and flat SingleFrame refinement gaps on modeled x86-64 and ARM64 semantics, dogfooded a 256-byte PrintableBinary codec (and committed its replay crate), added pure-Nix Lean 4.33.1 wasm32 and AArch64 reference models cross-checking the canonical 16-byte fill_and_xor fixture, and cut Stage 1 MIR compilation ~12x (~3h -> ~15m) and full unseeded Stage 1->5 self-hosted verification ~3.75x (~7.5h -> ~2h)."
    , highlights =
        [ { commit = "a9c1f59f5"
          , badge = "Refinement Closed"
          , title = "MirToMem + Unified Single-Frame Flat ByteMem Proofs (x86-64 & ARM64)"
          , summary = "Closed five modeled refinement gaps (C-1/H-2/H-3/H-4/M-1): proved direct lowering from modeled MIR WithStorage/Loop statements to MemLoop (MirToMem.antt, 55 decls, exporting CostLe/mem_eq/peak_eq) and unified stack buffers, 8-byte LE locals, and caller saved-frame slots inside one flat ByteMem on both x86-64 (60 decls) and ARM64 (62 decls), with checked/unchecked equations exported on SingleFrameOutcome."
          , proofDetail = "Replaced fixed-size scratch assumptions with a dynamic non-vacuous max_scratch high-water mark (exact 32 B on x86-64, 24 B on ARM64) and stepped per-instruction micro-semantics on both x86-64 and ARM64 SIMD models — proving OOB writes cannot clobber locals or saved return addresses."
          , controlNote = "All 4 Nix proof checks (rules, x64-codegen, arm64-codegen, hardening) pass with semantic mutation controls rejected — including valid-32-bit instruction swaps via llvm-mc, SVL threshold/dispatch mutations, +1 nop-per-trip mutants, and OOB-into-frame writes."
          }
        , { commit = "7896e7676"
          , badge = "Dogfooding + UX"
          , title = "PrintableBinary Codec Dogfood, Per-Callee Cost Diagnostics & --weak-contracts"
          , summary = "Gave a fresh LLM a standalone spec for a 256-byte PrintableBinary codec with zero prior context. It proved single-byte round-trip (roundtrip_256), single-byte injectivity across all 65,536 pairs (encode_byte_injective), and 52 #![bounded] leaf/dispatch functions (now preserved permanently at lab/codec/printable_binary/), while exposing two real compiler bugs (generic struct array layouts and --trial --only on #![bounded] crates)."
          , proofDetail = "Upgraded failed #![bounded] diagnostics to print per-callee symbolic cost breakdowns alongside verbatim AnTT counterexamples, and wired --weak-contracts to flag vacuous or redundant preconditions before code ships. Arbitrary-slice encode_slice/decode_slice composition remains an explicit open follow-up."
          , controlNote = "33 MFIC controls in bounded.sh (7 positive, 6 contract refusals, 18 theorem refusals, 2 diagnostic controls — including tight N vs N-1 boundaries on steps 7/6, mem_bytes 8/7, space 96/95) plus contract_strength_test and lab/codec/printable_binary/check.sh."
          }
        , { commit = "7800668da"
          , badge = "Lean 4.33.1 + WASM"
          , title = "Pure Offline Nix Lean 4.33.1 wasm32 & Fail-Closed AArch64 Reference Models"
          , summary = "Built zero-dependency Lean 4.33.1 operational semantics for wasm32 (3,184 lines, zero Python, zero network) and hardened AArch64 (fail-closed unmapped LDR/LDRB, strict 16-byte SP alignment fault, Darwin x18 prohibition, STP/LDP) as an independent cross-check alongside AnTT."
          , proofDetail = "Both models compile with --trust=0 and #print axioms restricted strictly to [propext, Quot.sound] — zero sorry, zero unsafe, zero custom axioms — and A64Test.fill_and_xor_agrees_with_antt cross-checks the exact canonical 16-byte fill_and_xor witness (XOR=32, all 16 bytes [7, 10, ..., 52]) against Arm64Codegen.MemExamples."
          , controlNote = "Automated mutation checks reject both a 16-byte model-disagreement patch and a silent-zero unmapped-read patch in A64Test; wired into checks.x86_64-linux.test and Mechatron Prime CI."
          }
        , { commit = "077adf999"
          , badge = "Stage 1->5 Speed"
          , title = "Memory-Guarded Parallel Stage 1->5 Bootstrap (~12x Stage 1 MIR, ~3.75x Full)"
          , summary = "Replaced the hardcoded 2-job bottleneck in the 5-stage compiler bootstrap with dynamic NIX_BUILD_CORES capped by MemAvailable / 2.5 GiB, keeping the entire unseeded Stage 1->5 self-hosting fixed point bit-identical while slashing turnaround time."
          , proofDetail = "All 29 Nix derivations build cleanly from scratch on x86-64 Linux (Stage 4 == Stage 5 bit-identical) and all 11 native derivations pass --rebuild on physical Apple M4 Max macOS in 12m08s."
          , controlNote = "Stage 1 MIR compilation (2,680 batches) dropped from ~3h to ~15m (~12x); full unseeded Stage 1->5 ./test dropped from ~7.5h to ~2h (~3.75x) with zero OOMs."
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
            [ ( "MFIC Controls", "33+ controls (incl. tight N/N-1)" )
            , ( "Diagnostics", "Per-callee breakdown + counterexample" )
            , ( "Dogfooded", "pb3b single-byte codec (52 leaves)" )
            ]
      , explanation = "Functions in #![bounded] crates declare concrete parametric upper bounds on MIR abstract steps, linear memory traffic, and peak transient space. The prover extracts symbolic MIR cost expressions and asks AnTT to prove them — emitting per-callee breakdowns and verbatim counterexamples when violated."
      , honestGap = "MIR abstract steps are distinct from retired target instructions and wall-clock time; connecting frontend #![bounded] MIR bounds directly to emitted machine-instruction certificates on the same program is an active milestone."
      }
    , { id = MirLayer
      , title = "2. MIR Semantics & Refinement (Rules + MirToMem)"
      , subtitle = "Rules.Agree + Rules.Cost + Rules.MemLoop + MirToMem"
      , status = "Proved in AnTT (55 MirToMem decls, 0 holes)"
      , metrics =
            [ ( "Memory Model", "WASM-style linear view + proven offsets" )
            , ( "Refinement", "Modeled MIR -> MemLoop + CostLe" )
            , ( "Cost Algebra", "(steps+, mem_bytes+, space max)" )
            ]
      , explanation = "Admitted modeled MIR programs operate over linear byte views with proven offsets and static call-DAG depth bounds. MirToMem.antt proves that modeled MIR WithStorage, guarded bounds checks, copy-propagated locals, and counted while-loops refine Rules.MemLoop with identical output bytes and exported CostLe / mem_bytes / peak_mem correspondence."
      , honestGap = "No checked parser/validator yet connects serialized compiler MirFile binaries automatically into Rules.MirToMem.MirStmt; general heap allocation, trait objects, and threads remain outside the admitted subset."
      }
    , { id = X64Layer
      , title = "3a. x86-64 Linux ELF Backend (X64Codegen + SingleFrame)"
      , subtitle = "Standalone emitter · AVX2 + scalar tail · %r15-free"
      , status = "346 AnTT decls admitted · Zen 2 & Zen 4 tested"
      , metrics =
            [ ( "AnTT Proofs", "346 decls (stepped SIMD + SingleFrame)" )
            , ( "Frame Bound", "Dynamic max_scratch = 32 B exact" )
            , ( "Full Oracle", "4,125 B nonuniform buffer + 0 guards" )
            ]
      , explanation = "Standalone x86_64-emit produces zero-libc Linux ELF binaries with explicit RW non-executable stack and cold CPUID/XGETBV probe included in the startup instruction count. SingleFrame exports checked/unchecked source-eval equations, and X64Codegen.Simd steps lowered micro-instructions directly."
      , honestGap = "The standalone .rt emitter, assembly text printer, llvm-mc, and ld remain in the TCB (checked by full-buffer differential testing and emitter-mutation rebuilds rather than verified extraction or binary decoding of linked .text bytes)."
      }
    , { id = Arm64Layer
      , title = "3b. ARM64 ELF & Apple Silicon Mach-O (Arm64Codegen + SingleFrame)"
      , subtitle = "Standalone emitter · x18-free · NEON + SME2 (SVL >= 64)"
      , status = "556 AnTT decls · Qualified on Apple M4 Max"
      , metrics =
            [ ( "Word Audit", "31/31 llvm-mc + 28/28 inst.rt bijection" )
            , ( "Dispatch Model", "SVL >= 64 SME2 · 9-inst short-SVL" )
            , ( "Warm vs Cold", "Memoized _main vs external sysctlbyname" )
            ]
      , explanation = "Pairs a standalone x18-free AArch64 emitter with stepped SIMD micro-semantics, llvm-mc word verification (plus valid-32-bit semantic negative controls), explicit SVL >= 64 / short-SVL fallback modeling, and CrossArchSimd theorems proving bytewise equality with x86-64."
      , honestGap = "Standalone tool (arm64-emit), not yet plumbed as `rattle build --target arm64-macos`; Darwin warm certificates exclude first-call external `_sysctlbyname` and OS `dyld` startup, and linked Mach-O bytes are not yet formally decoded back into AnTT."
      }
    , { id = KernelLayer
      , title = "4. Hardened AnTT Kernel, Lean 4.33.1 Models & Pure Nix"
      , subtitle = "Native Linux/macOS + wasm32-wasip1 · Zero Python, Zero Docker"
      , status = "Live in this browser via antt.wasm!"
      , metrics =
            [ ( "WASM Binary", "17 MiB gz · ~170-650 ms warm checks" )
            , ( "Lean 4.33.1", "16 B fill_and_xor cross-check (--trust=0)" )
            , ( "Reproducibility", "Single flake.lock · Stage 4 == Stage 5" )
            ]
      , explanation = "Proofs are checked by AnTT and cross-checked on the canonical 16-byte fill_and_xor fixture against zero-dependency Lean 4.33.1 wasm32 and AArch64 models inside pure offline Nix derivations. The same AnTT Rust workspace compiles to wasm32-wasip1 for live browser verification."
      , honestGap = "Honest TCB disclosure: the browser WASM build runs the fast `antt-judge` kernel (the Aeneas-verified `proved` kernel runs natively on Linux/macOS); Lean cross-checks cover the scalar/frame fixture, not yet SIMD; independent multi-host clean rebuilds remain to be published."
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
