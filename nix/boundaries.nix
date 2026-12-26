# Compare source membership, independent of the current Nix store cache.
# These are direct inputs. A changed compiler also invalidates its consumers.
{ pkgs, sources, units, restriction, nativeByte, arm64Emit, x64Emit }:
let
  inherit (pkgs) lib;
  inputs = units.files // {
    checker = sources.checkerFiles;
    early = sources.stageFiles 1;
    late = sources.stageFiles 4;
    lean = sources.leanFiles;
    pilot = sources.pilotFiles;
    filter = restriction.filterFiles;
    corpus = restriction.corpus;
    nativeCapture = nativeByte.captureFiles;
    nativeProbe = nativeByte.probeFiles;
    arm64Compiler = arm64Emit.compilerFiles;
    arm64Check = arm64Emit.checkFiles;
    x64Compiler = x64Emit.compilerFiles;
    x64Check = x64Emit.checkFiles;
  };
  select = path: lib.attrNames (lib.filterAttrs (_: files:
    lib.fileset.toList (lib.fileset.intersection files (../. + "/${path}")) != []
  ) inputs);
  compiler = [ "early" "late" ];
  checker = [ "checker" ] ++ compiler;
  cases = {
    "lab/codec/bytewise.lua" = [ "codec" "growth" ];
    "lab/codec/character_map.txt" = [ "codec" "growth" "proofs" ];
    "lab/codec/measure.lua" = [ "growth" ];
    "lab/determinism/domain/src/Entry.antt" = [ "arm64-codegen" "domain" "native-byte" "rules" "runs" "storage" "validator" "x64-codegen" ];
    "lab/determinism/domain/src/Packed.antt" = [ "domain" "runs" ];
    "lab/determinism/rules/src/Dag.antt" = [ "arm64-codegen" "rules" "validator" "x64-codegen" ];
    "lab/determinism/rules/check" = [ "rules" ];
    "lab/backend/arm64/proofs/src/Lower.antt" = [ "arm64-codegen" "validator" "x64-codegen" ];
    "lab/backend/arm64/proofs/check" = [ "arm64-codegen" ];
    "lab/backend/arm64/emit.rt" = [ "arm64Check" "arm64Compiler" ];
    "lab/backend/arm64/check" = [ "arm64Check" ];
    "lab/backend/x86_64/proofs/src/CrossArch.antt" = [ "x64-codegen" ];
    "lab/backend/x86_64/proofs/check" = [ "x64-codegen" ];
    "lab/backend/x86_64/emit.rt" = [ "x64Check" "x64Compiler" ];
    "lab/backend/x86_64/check" = [ "x64Check" ];
    "lab/determinism/runs/src/Budget.antt" = [ "runs" ];
    "lab/determinism/runs/src/Image.antt" = [ "corpus" "runs" ];
    "lab/determinism/runs/src/Startup.antt" = [ "corpus" "runs" ];
    "lab/determinism/runs/src/Fixture.antt" = [ "corpus" "native-byte" "runs" "storage" ];
    "lab/determinism/runs/src/Serialized.antt" = [ "corpus" "native-byte" "runs" "storage" ];
    "lab/determinism/runs/src/Statics.antt" = [ "native-byte" "runs" "storage" ];
    "lab/determinism/mir/extract.lua" = [ "corpus" "nativeCapture" ];
    "lab/determinism/mir/storage.rt" = [ "arm64Check" "corpus" "nativeCapture" "x64Check" ];
    "lab/determinism/storage/src/Input.antt" = [ "corpus" "native-byte" "nativeCapture" "storage" ];
    "lab/determinism/storage/src/Agreement.antt" = [ "native-byte" "storage" ];
    "lab/determinism/storage/check" = [ "storage" ];
    "lab/determinism/native-byte/capture" = [ "nativeCapture" ];
    "lab/determinism/native-byte/probe" = [ "nativeProbe" ];
    "lab/determinism/native-byte/check" = [ "native-byte" ];
    "lab/determinism/native-byte/src/Image.antt" = [ "native-byte" "nativeProbe" ];
    "lab/determinism/native-byte/src/Wrapper.antt" = [ "native-byte" "nativeProbe" ];
    "lab/determinism/native-byte/src/Bridge.antt" = [ "native-byte" ];
    "rattle/logic/guarantees/src/Crates.antt" = compiler ++ [ "native-byte" "runs" "storage" "validator" ];
    "lab/determinism/runs/src/Policy.antt" = [ "native-byte" "runs" "storage" ];
    "lab/determinism/mir/stack" = [ "corpus" ];
    "rattle/logic/semantics/machine/src/Machine.antt" = compiler ++ [ "native-byte" "runs" "storage" "validator" ];
    "rattle/third_party/minirust/logic/semantics/memory/src/Memory.antt" = compiler ++ [ "native-byte" "runs" "storage" "validator" ];
    "rattle/logic/semantics/denotation/src/Vectors.antt" = [ "arm64-codegen" "domain" "early" "late" "native-byte" "rules" "runs" "storage" "validator" "x64-codegen" ];
    "rattle/third_party/lean4/logic/semantics/integers/src/Integer.antt" = [ "arm64-codegen" "domain" "early" "late" "native-byte" "rules" "runs" "storage" "validator" "x64-codegen" ];
    "lab/validator/src/Check.antt" = [ "validator" ];
    "lab/validator/check" = [ "validator" ];
    "rattle/compiler/cli/verified/src/main.rt" = [ "early" "filter" "late" "nativeCapture" ];
    "lab/determinism/admit.lua" = [ "effects" ];
    "lab/determinism/schedules.lua" = [ "schedules" ];
    "lab/determinism/mir/restrict.rt" = [ "corpus" "filter" ];
    "lab/determinism/mir/choice.rt" = [ "corpus" ];
    "lab/proofs/src/Codec.antt" = [ "proofs" ];
    "lab/machine" = [ "machine" ];
    "lab/simd/amd64/src/main.rt" = [ "pilot" ];
    "lab/metal/amd64/src/Decode.antt" = [ "pilot" ];
    "lab/simd/arm/neon.c" = [];
    "lab/arm64/xor.s" = [];
    "lab/pilot/src/main.rt" = [ "pilot" ];
    "lab/pilot/src/table.rt" = [ "codec" "pilot" ];
    "lab/pilot/proofs/Lib.antt" = [ "pilot" ];
    "lab/pilot/specs/Lib.antt" = [ "codec" "pilot" "proofs" ];
    "lab/verdict" = [ "pilot" ];
    "rattle/compiler/cli/rattle/profile.txt" = [ "late" ];
    "rattle/compiler/mir/src/body.rt" = compiler;
    "rattle/library/core/src/lib.rt" = compiler;
    "rattle/library/std/src/lib.rt" = compiler;
    "rattle/library/arena/tests" = [];
    "rattle/library/bump/tests" = [];
    "rattle/library/core/tests" = [];
    "rattle/library/heap/tests" = [];
    "rattle/library/std/tests" = [];
    "rattle/tests" = [];
    "rattle/examples" = [];
    "rattle/docs" = [];
    "antt/fixtures" = [];
    "antt/mathlib" = [];
    "antt/crates/antt-elab/build.rs" = checker;
    "rattle/bootstrap/image/allocator.rs" = checker;
    "rattle/bootstrap/image/memory.rs" = checker;
    "rattle/third_party/llvm-libc/bootstrap/image/memory.rs" = checker;
    "x86-model/x86/antt" = compiler;
    "x86-model/x86-run" = [ "lean" ];
    "x86-model/x86/example" = [ "lean" ];
  };
  results = lib.mapAttrs (path: wanted:
    let found = select path; in
    if found == wanted then found else
    throw "unexpected build inputs for ${path}: expected ${builtins.toJSON wanted}, got ${builtins.toJSON found}"
  ) cases;
in pkgs.writeText "rattle-source-boundaries.json" (builtins.toJSON results)
