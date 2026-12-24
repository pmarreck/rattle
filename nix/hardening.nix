# Standalone fork hygiene and AnTT spec-vacuity gate (HOLE-006, HOLE-007,
# HOLE-010, HOLE-012, zero fork axioms/holes). Runs on x86_64-linux,
# aarch64-linux, and aarch64-darwin without requiring the compiler bootstrap.
{ pkgs, antt, root ? ../. }:
let
  inherit (pkgs) lib;
  srcFiles = lib.fileset.unions (map (p: root + "/${p}") [
    "lab/hardening/check"
    "antt/lib" "antt/third_party"
    "lab/determinism/domain" "lab/determinism/rules" "lab/determinism/runs"
    "lab/determinism/storage" "lab/determinism/native-byte"
    "lab/backend/arm64" "lab/backend/x86_64" "lab/arm64" "lab/simd"
    "lab/validator"
    "lab/proofs" "lab/pilot" "lab/metal" "rattle/compiler/syntax/specs"
  ]);
in pkgs.runCommand "rattle-hardening" {
  nativeBuildInputs = with pkgs; [ bash coreutils findutils gnugrep gnused perl antt ];
  src = lib.fileset.toSource { inherit root; fileset = srcFiles; };
} ''
  export HOME="$TMPDIR/home"
  mkdir -p "$HOME"
  cd "$src"
  bash lab/hardening/check
  touch "$out"
''
