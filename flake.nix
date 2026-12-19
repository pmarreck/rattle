{
  description = "Rattle verification experiments on x86-64 Linux";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.profiling.url = "github:pmarreck/performance_profiling/0558030ff4686c9fd7d54799ad260899736989df";

  outputs = { self, nixpkgs, profiling }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      bootstrap = import ./nix/bootstrap.nix { inherit pkgs; };
      experiments = import ./nix/experiments.nix { inherit pkgs; };
      profiler = profiling.packages.${system}.default;
      lua = pkgs.luajit.withPackages (p: [ p.lua-cjson ]);
      tools = with pkgs; [ bash coreutils diffutils gnugrep gnused gitMinimal jq lua profiler ];
      snapshot = pkgs.lib.fileset.toSource {
        root = ./.;
        fileset = pkgs.lib.fileset.unions [ ./lab ./profiling.json ./antt ./rattle ./x86-model ];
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
      suite = runner "suite" [ bootstrap.antt bootstrap.rattle experiments.bazel experiments.x86 pkgs.util-linux ] ''
        bash lab/check && bash lab/machine && bash lab/verdict "$1"
      '';
    in {
      packages.${system} = bootstrap // experiments // {
        inherit profiler lua growth suite;
        default = bootstrap.rattle;
      };
      checks.${system}.test = pkgs.runCommand "rattle-check" {
        nativeBuildInputs = tools ++ [ bootstrap.antt ];
      } ''
        cd ${snapshot}
        bash lab/check
        test -x ${bootstrap.rattle}/bin/rattle
        test -x ${experiments.bazel}/bin/bazel
        test -x ${experiments.x86}/bin/x86-run
        touch "$out"
      '';
    };
}
