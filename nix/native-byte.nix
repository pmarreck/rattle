# Diagnostic images for the live-byte fixture only. Keep capture separate
# from the byte probe and AnTT proof so edits do not force recompilation.
{ pkgs, bootstrap, restriction }:
let
  inherit (pkgs) lib;
  src = paths: lib.fileset.toSource { root = ../.; fileset = lib.fileset.unions paths; };
  captureFiles = lib.fileset.unions [
    ../lab/determinism/native-byte/capture
    ../lab/determinism/mir/storage.rt
    ../lab/determinism/mir/extract.lua
    ../lab/determinism/storage/src/Input.antt
    ../rattle/compiler/cli/verified/src
  ];
  probeFiles = lib.fileset.unions [
    ../lab/determinism/native-byte/probe
    ../lab/determinism/native-byte/src/Image.antt
    ../lab/determinism/native-byte/src/Wrapper.antt
  ];
  captureTools = with pkgs; [ bash coreutils gnutar gnugrep gnused luajit bootstrap.rattle ];
  probeTools = with pkgs; [ bash coreutils diffutils gnugrep gnused binutils-unwrapped ];
  images = pkgs.runCommand "rattle-native-byte-images" {
    nativeBuildInputs = captureTools;
    MIR_BASE = restriction.base;
    MIR_CORE = "${restriction.core}/rattle/library/core";
    MIR_FILTER = "${restriction.filter}/bin/filter";
    src = src [ captureFiles ];
  } ''
    cd "$src"
    bash lab/determinism/native-byte/capture
    chmod 644 "$out"/3/*.elf "$out"/4/*.elf
  '';
  probe = pkgs.runCommand "rattle-native-byte-probe" {
    nativeBuildInputs = probeTools;
    src = src [ probeFiles ];
  } ''
    cd "$src"
    bash lab/determinism/native-byte/probe ${images}
    touch "$out"
  '';
  launcher = pkgs.writeShellScriptBin "native-probe" ''
    export PATH=${lib.makeBinPath probeTools}
    exec bash lab/determinism/native-byte/probe ${images}
  '';
in { inherit images probe launcher captureFiles probeFiles; }
