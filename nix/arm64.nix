# Assemble both objects on every host. On ARM, also link and run the
# matching object. The compiler bootstrap is outside this source closure.
{ pkgs, antt, runsFiles, nativeByteFiles }:
let
  inherit (pkgs) lib;
  host = pkgs.stdenv.hostPlatform;
  native = host.isAarch64;
  stdenv = if native && host.isLinux then pkgs.pkgsStatic.stdenv else pkgs.stdenv;
  mode = if !native then "cross" else if host.isDarwin then "darwin" else "linux";
in stdenv.mkDerivation {
  name = "arm64-leaf-proof";
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../lab/arm64 ../lab/determinism/mir/shared.rt ../lab/determinism/mir/storage.rt
      ../lab/simd/arm/check.c runsFiles nativeByteFiles
    ];
  };
  nativeBuildInputs = with pkgs; [ antt llvmPackages.llvm gawk gnused gnugrep diffutils ];
  dontConfigure = true;
  buildPhase = ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    bash lab/arm64/check ${mode}
  '';
  installPhase = "touch $out";
}
