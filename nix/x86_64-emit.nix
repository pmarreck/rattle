# Isolated MIR-to-x86-64 zero-guard compiler and end-to-end check.
{ pkgs, bootstrap, restriction, arm64Emit }:
let
  inherit (pkgs) lib;
  src = paths: lib.fileset.toSource { root = ../.; fileset = lib.fileset.unions paths; };
  compilerFiles = lib.fileset.unions [
    ../lab/backend/x86_64/build
    ../lab/backend/x86_64/main.rt
    ../lab/backend/x86_64/types.rt
    ../lab/backend/x86_64/bounds.rt
    ../lab/backend/x86_64/cost.rt
    ../lab/backend/x86_64/dag.rt
    ../lab/backend/x86_64/simd.rt
    ../lab/backend/x86_64/inst.rt
    ../lab/backend/x86_64/emit.rt
    ../rattle/compiler/cli/verified/src/streams.rt
  ];
  checkFiles = lib.fileset.unions [
    compilerFiles
    ../lab/backend/x86_64/check
    ../lab/backend/arm64/fixtures
    ../lab/determinism/mir/answer.rt
    ../lab/determinism/mir/shared.rt
    ../lab/determinism/mir/branch.rt
    ../lab/determinism/mir/storage.rt
    ../lab/determinism/mir/cycle.rt
    ../lab/determinism/mir/nested.rt
    ../lab/determinism/mir/indirect.rt
    ../lab/determinism/mir/generic.rt
    ../lab/determinism/mir/missing.rt
  ];
  compiler = pkgs.runCommand "rattle-x86_64-emit" {
    MIR_BASE = restriction.base;
    nativeBuildInputs = [ bootstrap.rattle pkgs.bash pkgs.coreutils ];
    src = src [ compilerFiles ];
  } ''
    cd "$src"
    bash lab/backend/x86_64/build "$TMPDIR/out"
    install -Dm755 "$TMPDIR/out/x86_64-emit" "$out/bin/x86_64-emit"
  '';
  check = pkgs.runCommand "rattle-x86_64-emit-check" {
    nativeBuildInputs = with pkgs; [
      bootstrap.rattle bash coreutils diffutils gnutar gnugrep gnused llvmPackages.llvm binutils-unwrapped
    ];
    X86_64_EMIT = "${compiler}/bin/x86_64-emit";
    ARM64_EMIT = "${arm64Emit.compiler}/bin/arm64-emit";
    MIR_BASE = restriction.base;
    MIR_FILTER = "${restriction.filter}/bin/filter";
    MIR_CORE = "${restriction.core}/rattle/library/core";
    src = src [ checkFiles ];
  } ''
    cd "$src"
    bash lab/backend/x86_64/check
    touch "$out"
  '';
in { inherit compiler check compilerFiles checkFiles; }
