{
  description = "Rattle experiments on x86-64 Linux and standalone AnTT on ARM64 Linux and macOS";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.profiling.url = "github:pmarreck/performance_profiling/0558030ff4686c9fd7d54799ad260899736989df";

  outputs = { self, nixpkgs, profiling }:
    let
      system = "x86_64-linux";
      arm = system: import ./nix/arm.nix { pkgs = nixpkgs.legacyPackages.${system}; };
      pkgs = nixpkgs.legacyPackages.${system};
      sources = import ./nix/sources.nix { inherit (pkgs) lib; };
      bootstrap = import ./nix/bootstrap.nix { inherit pkgs sources; };
      seed = import ./nix/seed.nix { inherit pkgs; };
      development = import ./nix/bootstrap.nix { inherit pkgs sources seed; };
      experiments = import ./nix/experiments.nix { inherit pkgs sources; };
      profiler = profiling.packages.${system}.default;
      lua = pkgs.luajit.withPackages (p: [ p.lua-cjson ]);
      units = import ./nix/units.nix { inherit pkgs lua profiler bootstrap experiments; };
      nativeByte = import ./nix/native-byte.nix { inherit pkgs bootstrap restriction; };
      arm64Emit = import ./nix/arm64-emit.nix { inherit pkgs bootstrap restriction; };
      x64Emit = import ./nix/x86_64-emit.nix { inherit pkgs bootstrap restriction arm64Emit; };
      boundaries = import ./nix/boundaries.nix { inherit pkgs sources units restriction nativeByte arm64Emit x64Emit; };
      arm64 = import ./nix/arm64.nix {
        inherit pkgs;
        antt = bootstrap.antt;
        runsFiles = units.files.runs;
        nativeByteFiles = units.files.native-byte;
      };
      locks = import ./nix/locks.nix { inherit pkgs sources; };
      hardening = import ./nix/hardening.nix { inherit pkgs; antt = bootstrap.antt; };
      anttWasm = import ./nix/wasm.nix { inherit pkgs sources; };
      site = import ./nix/site.nix { inherit pkgs anttWasm; };
      leanModels = import ./nix/lean-models.nix { inherit pkgs; inherit (experiments) lean; };
      restriction = import ./nix/restriction.nix { inherit pkgs sources bootstrap; };
      tools = with pkgs; [ bash coreutils diffutils gnugrep gnused gitMinimal jq lua profiler ];
      snapshot = pkgs.lib.fileset.toSource {
        root = ./.;
        fileset = pkgs.lib.fileset.unions [
          (pkgs.lib.fileset.difference ./lab (pkgs.lib.fileset.unions [
            ./lab/determinism/mir ./lab/determinism/native-byte/capture
            ./lab/determinism/native-byte/probe ./lab/backend/arm64/build
            ./lab/backend/arm64/check ./lab/backend/arm64/types.rt
            ./lab/backend/arm64/bounds.rt ./lab/backend/arm64/cost.rt
            ./lab/backend/arm64/dag.rt ./lab/backend/arm64/simd.rt
            ./lab/backend/arm64/mem.rt ./lab/backend/arm64/emit.rt
            ./lab/backend/arm64/main.rt ./lab/backend/arm64/count.c
            ./lab/backend/arm64/run-native
            ./lab/backend/x86_64/build ./lab/backend/x86_64/check
            ./lab/backend/x86_64/types.rt ./lab/backend/x86_64/cost.rt
            ./lab/backend/x86_64/bounds.rt ./lab/backend/x86_64/dag.rt
            ./lab/backend/x86_64/simd.rt ./lab/backend/x86_64/inst.rt ./lab/backend/x86_64/emit.rt
            ./lab/backend/x86_64/main.rt
            ./lab/simd/arm ./lab/arm64
          ]))
          # The linked cost check sources the same fixtures as the prover tests.
          ./rattle/tests/prover/bounded-layouts.sh
          # Inputs for the isolated zlib proof experiments in lab/cost.
          ./rattle/examples/zlib/common/src/code.rt
          ./rattle/examples/zlib/common/proofs/Code.antt
          ./rattle/examples/zlib/common/proofs/Invariants/Code.antt
          ./rattle/examples/zlib/inflate/src/table.rt
          ./rattle/examples/zlib/inflate/proofs/Table.antt
          ./rattle/examples/zlib/inflate/proofs/Invariants/Table.antt
          ./rattle/examples/zlib/inflate/proofs/Symbols.antt
          ./rattle/examples/zlib/inflate/specs/Symbols.antt
          ./rattle/examples/zlib/lemmas/specs/Lib.antt
          (sources.stageFiles 5)
        ];
      };
      runner = name: deps: commands: pkgs.writeShellScriptBin name ''
        set -uo pipefail
        export PATH=${pkgs.lib.makeBinPath (tools ++ deps)}
        cd ${snapshot} || exit 1
        ${commands}
      '';
      growth = pkgs.writeShellScriptBin "growth" ''
        export PATH=${pkgs.lib.makeBinPath tools}
        exec bash lab/codec/growth
      '';
      suite = runner "suite" [
        bootstrap.antt bootstrap.rattle experiments.bazel experiments.x86
        pkgs.util-linux pkgs.binutils-unwrapped pkgs.time
        pkgs.gawk pkgs.llvmPackages.llvm  # verify_words.sh
        pkgs.findutils pkgs.gnutar pkgs.stdenv.cc  # lab/separate
      ] ''
        export MIR_FILTER=${restriction.filter}/bin/filter
        export ARM64_EMIT=${arm64Emit.compiler}/bin/arm64-emit X64_EMIT=${x64Emit.compiler}/bin/x86_64-emit
        export LLVM_BIN=${pkgs.llvmPackages.llvm}/bin LLD_BIN=${pkgs.llvmPackages.lld}/bin
        bash lab/check &&
          bash lab/machine && bash lab/verdict "$1"
      '';
    in {
      packages.aarch64-darwin = (arm "aarch64-darwin").packages;
      packages.aarch64-linux = (arm "aarch64-linux").packages;
      checks.aarch64-darwin = (arm "aarch64-darwin").checks;
      checks.aarch64-linux = (arm "aarch64-linux").checks;
      packages.${system} = bootstrap // experiments // units.launchers // {
        inherit profiler lua growth suite;
        devKit = pkgs.symlinkJoin {
          name = "rattle-dev-tools";
          paths = builtins.attrValues units.launchers;
        };
        seeded = development.rattle;
        mirDependencies = restriction.base;
        dev-mir = restriction.launcher;
        dev-native-probe = nativeByte.launcher;
        arm64-emit = arm64Emit.compiler;
        x86_64-emit = x64Emit.compiler;
        antt-wasm = anttWasm.package;
        site = site.package;
        inherit (restriction) deterministic;
        default = bootstrap.rattle;
      };
      checks.${system} = let parts = units.checks // {
        inherit boundaries locks hardening arm64;
        antt-wasm = anttWasm.check;
        site-elm = site.check;
        lean-models = leanModels;
        mir = restriction.check;
        native-byte-probe = nativeByte.probe;
        arm64-emit = arm64Emit.check;
        x86_64-emit = x64Emit.check;
      }; in parts // {
        # It needs all the others, so `./test` can't leave one out.
        test = pkgs.runCommand "rattle-check" {} ''
          test -s ${boundaries}
          for check in ${pkgs.lib.escapeShellArgs (builtins.attrValues parts)}; do
            test -e "$check"
          done
          test -x ${bootstrap.rattle}/bin/rattle
          test -x ${experiments.bazel}/bin/bazel
          test -x ${experiments.x86}/bin/x86-run
          test -x ${suite}/bin/suite
          touch "$out"
        '';
      };
    };
}
