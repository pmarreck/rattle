# Host C probe for the instruction, independent of the Rattle compiler.
{ pkgs }:
let
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  stdenv = if darwin then pkgs.stdenv else pkgs.pkgsStatic.stdenv;
in stdenv.mkDerivation {
  name = "arm-neon-xor-check";
  src = ../lab/simd/arm;
  nativeBuildInputs = [ (if darwin then pkgs.llvmPackages.llvm else pkgs.binutils-unwrapped) ];
  dontConfigure = true;
  buildPhase = ''
    $CC -std=c11 -Wall -Werror -O0 -mgeneral-regs-only -c check.c
    $CC -std=c11 -Wall -Werror -O2 -c neon.c
    $CC check.o neon.o -o verify
    ./verify
    ${if darwin then "llvm-objdump" else "objdump"} -d neon.o | tee disassembly
    grep -E '[[:space:]]eor(\.16b[[:space:]]+v[0-9]+|[[:space:]]+v[0-9]+\.16b),' disassembly
  '';
  installPhase = "cp disassembly $out";
}
