# Offline Elm production build, verification checks, and static Show-and-Tell site assembly.
# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only
{ pkgs, anttWasm }:
let
  inherit (pkgs) lib elmPackages;
  elm = elmPackages.elm;

  elmHome = import ../site/nix/elm-home.nix {
    inherit pkgs elm;
    projects = [
      { elmJson = ../site/elm.json; sources = import ../site/elm-srcs.nix; }
    ];
  };

  elmCheckHome = import ../site/nix/elm-home.nix {
    inherit pkgs elm;
    projects = [
      { elmJson = ../site/elm.json; sources = import ../site/elm-srcs.nix; }
      { elmJson = ../site/review/elm.json; sources = import ../site/review/elm-srcs.nix; }
    ];
    extraSources = [ (import ../site/nix/test-runner-srcs.nix) ];
  };

  elmSrc = lib.fileset.toSource {
    root = ../site;
    fileset = lib.fileset.unions [
      ../site/elm.json
      ../site/src
    ];
  };

  checkSrc = lib.fileset.toSource {
    root = ../site;
    fileset = lib.fileset.unions [
      ../site/elm.json
      ../site/src
      ../site/tests
      ../site/review/elm.json
      ../site/review/src
    ];
  };

  staticSrc = lib.fileset.toSource {
    root = ../site;
    fileset = lib.fileset.unions [
      ../site/index.html
      ../site/style.css
      ../site/js
      ../site/assets
    ];
  };

  elmBundle = pkgs.stdenvNoCC.mkDerivation {
    pname = "rattle-site-elm";
    version = "0.1.0";
    src = elmSrc;
    nativeBuildInputs = [ elm pkgs.uglify-js ];
    buildPhase = elmHome + ''
      elm make src/Main.elm --optimize --output=elm.js
      uglifyjs elm.js --compress "pure_funcs=[F2,F3,F4,F5,F6,F7,F8,F9,A2,A3,A4,A5,A6,A7,A8,A9],pure_getters,keep_fargs=false,unsafe_comps,unsafe" \
        | uglifyjs --mangle --output elm.min.js
    '';
    installPhase = ''
      mkdir -p "$out"
      install -m 0644 elm.min.js "$out/elm.min.js"
    '';
  };

  check = pkgs.stdenvNoCC.mkDerivation {
    name = "rattle-site-elm-check";
    src = checkSrc;
    nativeBuildInputs = [
      elm
      elmPackages.elm-format
      elmPackages.elm-test-rs
      elmPackages.elm-review
      pkgs.nodejs
    ];
    buildPhase = elmCheckHome + ''
      export HOME="$TMPDIR"
      elm-format --validate src tests review/src
      elm-test-rs --offline --compiler "$(command -v elm)"
      elm-review --offline --compiler "$(command -v elm)"
    '';
    installPhase = ''
      echo "ALL SITE ELM FORMAT, TEST, AND REVIEW CHECKS PASSED!" > "$out"
    '';
  };

  package = pkgs.runCommand "rattle-show-and-tell-site" {
    nativeBuildInputs = [ pkgs.librsvg pkgs.wabt ];
    FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
  } ''
    set -euo pipefail
    export HOME="$TMPDIR"
    export XDG_CACHE_HOME="$TMPDIR/cache"
    mkdir -p "$out/js" "$out/assets" "$out/wasm" "$XDG_CACHE_HOME"
    install -m 0644 ${staticSrc}/index.html "$out/index.html"
    install -m 0644 ${staticSrc}/style.css "$out/style.css"
    install -m 0644 ${elmBundle}/elm.min.js "$out/elm.min.js"
    install -m 0644 ${staticSrc}/js/boot.js "$out/js/boot.js"
    install -m 0644 ${staticSrc}/js/wasi-worker.js "$out/js/wasi-worker.js"
    install -m 0644 ${staticSrc}/assets/favicon.svg "$out/assets/favicon.svg"
    install -m 0644 ${staticSrc}/assets/proof-pyramid.svg "$out/assets/proof-pyramid.svg"

    # Assemble real WebAssembly RFC 1950 Adler-32 Checked vs BCE benchmark module offline.
    wat2wasm ${../site/wasm/adler32_bench.wat} -o "$out/wasm/adler32_bench.wasm"

    # Generate deterministic PNG icon fallbacks and exact 1200x630 Open Graph preview card.
    rsvg-convert -w 32 -h 32 ${staticSrc}/assets/favicon.svg -o "$out/assets/favicon-32.png"
    rsvg-convert -w 180 -h 180 ${staticSrc}/assets/favicon.svg -o "$out/assets/apple-touch-icon.png"
    rsvg-convert -w 1200 -h 630 ${staticSrc}/assets/og-card.svg -o "$out/assets/og-card.png"

    # Ship the real Nix-built wasm32-wasip1 binaries (never mocked or replayed).
    ln -s ${anttWasm.package}/bin/antt.wasm.gz "$out/wasm/antt.wasm.gz"
    ln -s ${anttWasm.package}/bin/antt-core.wasm.gz "$out/wasm/antt-core.wasm.gz"
  '';
in { inherit package check; }
