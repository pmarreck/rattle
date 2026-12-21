{ pkgs, sources, bootstrap }:
let
  inherit (pkgs) lib;
  base = import ./mir.nix { inherit pkgs sources bootstrap; };
  src = paths: lib.fileset.toSource { root = ../.; fileset = lib.fileset.unions paths; };
  lab = ../lab/determinism/mir;
  corpus = lib.fileset.unions [ lab ../lab/determinism/runs/src/Image.antt
    ../lab/determinism/storage/src/Input.antt
    ../lab/determinism/runs/src/Startup.antt
    ../lab/determinism/runs/src/Fixture.antt ../lab/determinism/runs/src/Serialized.antt ];
  # Core imports files by relative symlink from vendored libraries.
  vendors = ../rattle/library/third_party;
  core = src ([ ../rattle/library/core/src ] ++ map
    (name: lib.fileset.maybeMissing (vendors + "/${name}/core"))
    (builtins.attrNames (builtins.readDir vendors)));
  tools = with pkgs; [ bash coreutils gnutar gnugrep gnused ];
  filterFiles = lib.fileset.unions [ (lab + "/build") (lab + "/restrict.rt") ../rattle/compiler/cli/verified/src ];
  filter = pkgs.runCommand "rattle-restricted-filter" {
    MIR_BASE = base;
    nativeBuildInputs = [ bootstrap.rattle ];
    src = src [ filterFiles ];
  } ''
    cd "$src"
    bash lab/determinism/mir/build "$TMPDIR/filter"
    install -Dm755 "$TMPDIR/filter/filter" "$out/bin/filter"
  '';
  deterministic = pkgs.writeShellScriptBin "deterministic" ''
    export PATH=${lib.makeBinPath tools}
    export MIR_CORE=${core}/rattle/library/core
    export MIR_FILTER=${filter}/bin/filter
    exec bash ${lab + "/compile"}
  '';
  check = pkgs.runCommand "rattle-restriction-check" {
    nativeBuildInputs = tools ++ [ pkgs.luajit pkgs.binutils-unwrapped pkgs.diffutils ];
    MIR_CORE = "${core}/rattle/library/core";
    MIR_FILTER = "${filter}/bin/filter";
    src = src [ corpus ];
  } ''
    cd "$src"
    bash lab/determinism/mir/check
    ${deterministic}/bin/deterministic <lab/determinism/mir/shared.rt >"$TMPDIR/shared"
    chmod +x "$TMPDIR/shared"
    status=0
    "$TMPDIR/shared" || status=$?
    test "$status" = 42
    touch "$out"
  '';
  launcher = pkgs.writeShellScriptBin "mir" ''
    export PATH=${lib.makeBinPath (tools ++ [ pkgs.luajit bootstrap.rattle pkgs.binutils-unwrapped pkgs.diffutils ])}
    export MIR_BASE=${base}
    unset MIR_CORE MIR_FILTER
    exec bash lab/determinism/mir/check
  '';
in { inherit base core filter deterministic check launcher filterFiles lab corpus; }
