# Compare source membership, independent of the current Nix store cache.
# These are direct inputs. A changed compiler also invalidates its consumers.
{ pkgs, sources, units, restriction }:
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
    "lab/determinism/domain/src/Entry.antt" = [ "domain" "runs" "storage" ];
    "lab/determinism/domain/src/Packed.antt" = [ "domain" "runs" ];
    "lab/determinism/runs/src/Budget.antt" = [ "runs" ];
    "lab/determinism/runs/src/Image.antt" = [ "corpus" "runs" ];
    "lab/determinism/runs/src/Startup.antt" = [ "corpus" "runs" ];
    "lab/determinism/runs/src/Fixture.antt" = [ "corpus" "runs" "storage" ];
    "lab/determinism/runs/src/Serialized.antt" = [ "corpus" "runs" "storage" ];
    "lab/determinism/runs/src/Statics.antt" = [ "runs" "storage" ];
    "lab/determinism/mir/extract.lua" = [ "corpus" ];
    "lab/determinism/storage/src/Input.antt" = [ "corpus" "storage" ];
    "lab/determinism/storage/src/Agreement.antt" = [ "storage" ];
    "lab/determinism/storage/check" = [ "storage" ];
    "rattle/logic/guarantees/src/Crates.antt" = compiler ++ [ "runs" "storage" ];
    "lab/determinism/runs/src/Policy.antt" = [ "runs" "storage" ];
    "lab/determinism/mir/stack" = [ "corpus" ];
    "rattle/logic/semantics/machine/src/Machine.antt" = compiler ++ [ "runs" "storage" ];
    "rattle/third_party/minirust/logic/semantics/memory/src/Memory.antt" = compiler ++ [ "runs" "storage" ];
    "rattle/logic/semantics/denotation/src/Vectors.antt" = [ "domain" "early" "late" "runs" "storage" ];
    "rattle/third_party/lean4/logic/semantics/integers/src/Integer.antt" = [ "domain" "early" "late" "runs" "storage" ];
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
