# Each component has both a cacheable isolated check and a tool launcher
# for uncached checks against live edits. Launchers contain no lab sources.
{ pkgs, lua, profiler, bootstrap, experiments, root ? ../. }:
let
  inherit (pkgs) lib;
  shell = with pkgs; [ bash coreutils diffutils gnugrep gnused ];
  modules = project: names: [ "lab/determinism/${project}/antt-project.json" "lab/determinism/${project}/src/Lib.antt" ]
    ++ map (name: "lab/determinism/${project}/src/${name}.antt") names;
  components = {
    codec = {
      paths = [ "lab/codec/check" "lab/codec/check.lua" "lab/codec/bytewise.lua"
        "lab/codec/character_map.txt" "lab/pilot/specs/Lib.antt" "lab/pilot/src/table.rt" ];
      tools = [ lua ];
      run = "bash lab/codec/check";
    };
    domain = {
      paths = [ "lab/determinism/domain" "antt/lib" "antt/third_party" "rattle/antt/lib"
        "rattle/third_party/lean4/logic/semantics/integers"
        "rattle/third_party/minirust/logic/semantics/language"
        "rattle/third_party/rust/logic/semantics/language" ]
        ++ map (name: "rattle/logic/semantics/${name}") [ "denotation" "ieee" "integers" "language" "trees" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/determinism/domain/check";
    };
    rules = {
      # General MIR rule, CallTree, DAG stack bound and determinism proofs.
      paths = lib.subtractLists [ "lab/determinism/domain" ] components.domain.paths
        ++ modules "domain" [ "Admission" "Closure" "Entry" "Scalar" "Witness" ]
        ++ [ "lab/determinism/rules" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/determinism/rules/check";
    };
    arm64-codegen = {
      # General AArch64 lowering, zero-per-call-guard soundness & llvm-mc encoding correspondence.
      paths = lib.subtractLists [ "lab/determinism/rules" ] components.rules.paths
        ++ modules "rules" [ "Agree" "Cost" "Dag" "Expr" "Machine" "MemLoop" "MirToMem" "Simd" "Stmt" ]
        ++ [ "lab/backend/arm64/proofs" "lab/backend/arm64/inst.rt" ];
      tools = [ bootstrap.antt pkgs.llvmPackages.llvm pkgs.gawk ];
      run = "bash lab/backend/arm64/proofs/check";
    };
    x64-codegen = {
      # General x86-64 lowering, zero-guard & cross-architecture equivalence proofs.
      paths = lib.subtractLists [ "lab/backend/arm64/proofs" "lab/backend/arm64/inst.rt" ] components.arm64-codegen.paths
        ++ [ "lab/backend/arm64/proofs/antt-project.json"
             "lab/backend/arm64/proofs/src"
             "lab/backend/x86_64/proofs" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/backend/x86_64/proofs/check";
    };
    validator = {
      # AnTT translation validator for real serialized MirFile bytes & linked AArch64 ELF64 binaries.
      paths = lib.subtractLists [ "lab/backend/arm64/proofs" "lab/backend/arm64/inst.rt" ] components.arm64-codegen.paths
        ++ [ "lab/backend/arm64/proofs/antt-project.json"
             "lab/backend/arm64/proofs/src"
             "rattle/third_party/minirust/logic/semantics/memory"
             "rattle/logic/guarantees/antt-project.json"
             "rattle/logic/guarantees/src/Crates.antt"
             "rattle/logic/guarantees/src/Lib.antt"
             "rattle/logic/guarantees/typecheck/antt-project.json"
             "rattle/logic/semantics/machine"
             "rattle/logic/semantics/memory"
             "lab/validator" ];
      tools = [ bootstrap.antt lua ];
      run = "bash lab/validator/check";
    };
    runs = {
      paths = components.domain.paths ++ [ "lab/determinism/runs"
        "rattle/third_party/minirust/logic/semantics/memory"
        "rattle/logic/guarantees/antt-project.json" "rattle/logic/guarantees/src/Crates.antt"
        "rattle/logic/guarantees/src/Lib.antt"
        "rattle/logic/guarantees/typecheck/antt-project.json"
        "rattle/logic/semantics/machine" "rattle/logic/semantics/memory" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/determinism/runs/check";
    };
    storage = {
      # Reuse only the imported proof modules. Changes to SIMD or the
      # other fixture's amd64 image should not invalidate this check.
      paths = lib.subtractLists [ "lab/determinism/domain" "lab/determinism/runs" ] components.runs.paths
        ++ modules "domain" [ "Admission" "Closure" "Entry" "Scalar" "Witness" ]
        ++ modules "runs" [ "Calls" "Capacity" "Cutoff" "Fair" "Fixture" "Invariant"
          "Link" "Observe" "Policy" "Reader" "Return" "Serialized" "Statics" ]
        ++ [ "lab/determinism/storage" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/determinism/storage/check";
    };
    native-byte = {
      # Keep image capture and host probes outside the standalone AnTT proof.
      paths = lib.subtractLists [ "lab/determinism/storage" ] components.storage.paths
        ++ modules "storage" [ "Agreement" "Cell" "Input" "Launch" "Paths" "Proof" "Witness" ]
        ++ [ "lab/determinism/native-byte/antt-project.json"
             "lab/determinism/native-byte/check"
             "lab/determinism/native-byte/src" ];
      tools = [ bootstrap.antt ];
      run = "bash lab/determinism/native-byte/check";
    };
    effects = {
      paths = [ "lab/determinism/admit.lua" "lab/determinism/check.lua" ];
      tools = [ lua ];
      run = "luajit lab/determinism/check.lua";
    };
    schedules = {
      paths = [ "lab/determinism/schedules.lua" ];
      tools = [ lua ];
      run = "luajit lab/determinism/schedules.lua";
    };
    proofs = {
      paths = [ "lab/proofs" "lab/codec/character_map.txt" "lab/pilot/specs/Lib.antt"
        "antt/lib" "antt/third_party" ];
      tools = [ lua bootstrap.antt ];
      run = "bash lab/proofs/check";
    };
    growth = {
      paths = [ "profiling.json" "lab/codec/growth" "lab/codec/measure.lua"
        "lab/codec/bytewise.lua" "lab/codec/character_map.txt" ];
      tools = [ lua profiler pkgs.gitMinimal pkgs.jq ];
      run = "bash lab/codec/growth";
    };
    policy = {
      paths = [ "build" "dev" "lab/build-policy" ];
      tools = [];
      run = "bash lab/build-policy";
    };
    machine = {
      paths = [ "lab/machine" ];
      tools = [ experiments.x86 ];
      run = "bash lab/machine";
    };
  };
  files = lib.mapAttrs (_: unit: lib.fileset.unions (map (p: root + "/${p}") unit.paths)) components;
  makeCheck = name: unit: pkgs.runCommand "rattle-${name}" {
    nativeBuildInputs = shell ++ unit.tools;
    src = lib.fileset.toSource { inherit root; fileset = files.${name}; };
  } ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    cd "$src"
    ${unit.run}
    touch "$out"
  '';
  launch = name: unit: pkgs.writeShellScriptBin name ''
    export PATH=${lib.makeBinPath (shell ++ unit.tools)}
    exec ${unit.run} "$@"
  '';
in {
  inherit files;
  checks = lib.mapAttrs makeCheck components;
  launchers = lib.mapAttrs' (name: unit: lib.nameValuePair "dev-${name}" (launch name unit)) (components // {
    metal = { tools = [ bootstrap.antt pkgs.binutils-unwrapped ]; run = "bash lab/simd/amd64/instructions"; };
    imports = { tools = [ pkgs.gitMinimal pkgs.gawk pkgs.findutils ]; run = "bash lab/lemmas/check"; };
    bazel = { tools = [ experiments.bazel pkgs.util-linux ]; run = "bash lab/develop"; };
  });
}
