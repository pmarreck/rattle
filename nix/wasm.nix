# Standalone WebAssembly (wasm32-wasip1) build and Wasmtime MFIC verification of AnTT.
# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only
{ pkgs, sources }:
let
  inherit (pkgs) lib;
  component = name: sha256: pkgs.fetchurl {
    url = "https://static.rust-lang.org/dist/2026-08-15/${name}-nightly-x86_64-unknown-linux-gnu.tar.gz";
    inherit sha256;
  };
  tools = [
    (component "cargo" "a00f701da31271c4fd1e1f1beb4a5b1fce24d734a7533cefacb347772ccfcf40")
    (component "rustc" "c55dd47911d44fb0f14f4aafcbfed83489e6bb5ca3849adc9a1a8d6cadb2dca0")
    (component "rust-std" "a35feec0624e680018e80408fd5dede4d434ba871b436cfe7a23dd6c7e36fbd0")
    (pkgs.fetchurl {
      url = "https://static.rust-lang.org/dist/2026-08-15/rust-std-nightly-wasm32-wasip1.tar.gz";
      sha256 = "04bl36rz1cp27pi8s2l4rfj5yb79ia9wi35ibzxkd7rsw83v6vn7";
    })
    (pkgs.fetchurl {
      url = "https://static.rust-lang.org/dist/2026-08-15/rust-src-nightly.tar.gz";
      sha256 = "0mwn6hlrrb6nmj2rg75vbgym9c4xmrh58043va0y0iqbnljb65x2";
    })
  ];
  rustWasm = pkgs.stdenv.mkDerivation {
    name = "rust-nightly-2026-08-15-wasm32-wasip1";
    dontUnpack = true;
    dontStrip = true;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib pkgs.zlib ];
    installPhase = ''
      for src in ${lib.escapeShellArgs tools}; do
        mkdir unpack
        tar xzf "$src" -C unpack --strip-components=1
        bash unpack/install.sh --prefix="$out" --disable-ldconfig
        rm -r unpack
      done
    '';
  };
  vendor = pkgs.rustPlatform.importCargoLock { lockFile = ../antt/Cargo.lock; };
  src = lib.fileset.toSource {
    root = ../.;
    fileset = sources.cargo;
  };
  package = pkgs.stdenv.mkDerivation {
    name = "antt-wasm32-wasip1";
    inherit src;
    nativeBuildInputs = [ rustWasm pkgs.gzip ];
    dontConfigure = true;
    dontStrip = true;
    CARGO_BUILD_JOBS = "4";
    CARGO_NET_OFFLINE = "true";
    buildPhase = ''
      export HOME="$TMPDIR/home" CARGO_HOME="$TMPDIR/cargo-home"
      mkdir -p "$HOME" "$CARGO_HOME" "$TMPDIR/merged-vendor"
      for d in ${vendor}/* ${rustWasm}/lib/rustlib/src/rust/library/vendor/*; do
        base="$(basename "$d")"
        if [[ ! -e "$TMPDIR/merged-vendor/$base" ]]; then
          ln -s "$d" "$TMPDIR/merged-vendor/$base"
        fi
      done
      cat > "$CARGO_HOME/config.toml" <<CONFIG
      [source.crates-io]
      replace-with = "vendored"
      [source.vendored]
      directory = "$TMPDIR/merged-vendor"
      [build]
      jobs = 4
      [target.wasm32-wasip1]
      rustflags = ["-C", "panic=unwind", "-C", "target-feature=+exception-handling", "-C", "link-arg=-zstack-size=16777216", "-C", "overflow-checks=on"]
      CONFIG
      cd antt
      cargo build --offline --release -Z build-std=std,panic_unwind --target wasm32-wasip1 -p antt -p antt-core
    '';
    installPhase = ''
      mkdir -p "$out/bin"
      install -m 0644 target/wasm32-wasip1/release/antt.wasm "$out/bin/antt.wasm"
      install -m 0644 target/wasm32-wasip1/release/antt-core.wasm "$out/bin/antt-core.wasm"
      gzip -9 -c "$out/bin/antt.wasm" > "$out/bin/antt.wasm.gz"
      gzip -9 -c "$out/bin/antt-core.wasm" > "$out/bin/antt-core.wasm.gz"
      ls -lh "$out/bin"
    '';
  };
  check = pkgs.runCommand "antt-wasm-check" {
    nativeBuildInputs = [ pkgs.wasmtime ];
  } ''
    set -euo pipefail
    export HOME="$TMPDIR"
    export XDG_CACHE_HOME="$TMPDIR/xdg-cache"
    work="$TMPDIR/work"
    mkdir -p "$work/src" "$work/cache" "$XDG_CACHE_HOME"

    cat > "$work/antt-project.json" <<'JSON'
{
  "name": "WasmTest",
  "src": "src"
}
JSON

    cat > "$work/src/Lib.antt" <<'ANTT'
pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub not : Bool → Bool
not tt = ff
not ff = tt

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub invol : (b : Bool) → Id Bool (not (not b)) b
unfolding not
invol tt = refl
invol ff = refl
ANTT

    mkdir -p "$work/bad/src"
    cat > "$work/bad/antt-project.json" <<'JSON'
{
  "name": "WasmBad",
  "src": "src"
}
JSON

    cat > "$work/bad/src/Lib.antt" <<'ANTT'
pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub not : Bool → Bool
not tt = ff
not ff = tt

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub bogus : Id Bool (not tt) tt
unfolding not
bogus = refl
ANTT

    # Precompile once at -O opt-level=0 so each invocation runs in milliseconds.
    wasmtime compile -W exceptions=y -O opt-level=0 ${package}/bin/antt.wasm -o "$work/antt.cwasm"
    wasmtime compile -W exceptions=y -O opt-level=0 ${package}/bin/antt-core.wasm -o "$work/antt-core.cwasm"

    # Positive control 1: full antt.wasm elaborator + fast kernel accepts a valid proof with default settings.
    if ! wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      --env ANTT_CACHE_DIR=/work/cache \
      "$work/antt.cwasm" check /work/src/Lib.antt > "$work/pos.out" 2>&1; then
      echo "FAIL: antt.wasm rejected valid Lib.antt!"
      cat "$work/pos.out"
      exit 1
    fi
    cat "$work/pos.out"
    grep -q "4 declaration(s) admitted, 0 rejected, 0 with holes" "$work/pos.out"

    # Positive control 2: compact browser arena (--arena-nodes 262144 --no-cache) also succeeds cleanly.
    if ! wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      "$work/antt.cwasm" check --no-cache --arena-nodes 262144 /work/src/Lib.antt > "$work/compact.out" 2>&1; then
      echo "FAIL: antt.wasm compact arena check failed!"
      cat "$work/compact.out"
      exit 1
    fi
    cat "$work/compact.out"
    grep -q "4 declaration(s) admitted, 0 rejected, 0 with holes" "$work/compact.out"

    # Positive control 3: antt.wasm prints core text and antt-core.wasm independently rechecks it with the judge kernel.
    if ! wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      "$work/antt.cwasm" print --no-cache --arena-nodes 262144 /work/src/Lib.antt > "$work/WasmTest.core.antt" 2>"$work/print.err"; then
      echo "FAIL: antt.wasm print failed!"
      cat "$work/print.err"
      exit 1
    fi
    if ! wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      "$work/antt-core.cwasm" --kernel new --show WasmTest.invol /work/WasmTest.core.antt > "$work/core_pos.out" 2>&1; then
      echo "FAIL: antt-core.wasm failed to recheck WasmTest.invol!"
      cat "$work/core_pos.out"
      exit 1
    fi
    cat "$work/core_pos.out"
    grep -q "WasmTest.invol" "$work/core_pos.out"
    grep -q "^passed$" "$work/core_pos.out"

    # Negative control 1: full antt.wasm MUST reject a false proof (not tt == tt, reducing to ff vs tt).
    if wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      "$work/antt.cwasm" check --no-cache --arena-nodes 262144 /work/bad/src/Lib.antt > "$work/neg.out" 2>&1; then
      echo "FAIL: antt.wasm accepted a false proof!"
      cat "$work/neg.out"
      exit 1
    fi
    cat "$work/neg.out"
    grep -q "TypeMismatch" "$work/neg.out"
    grep -q "3 declaration(s) admitted, 1 rejected, 0 with holes" "$work/neg.out"

    # Negative control 2: antt-core.wasm MUST reject a tampered core proof (not b == b instead of not (not b) == b).
    sed 's/"WasmTest.not" ("WasmTest.not" b)/"WasmTest.not" b/g' "$work/WasmTest.core.antt" > "$work/Tampered.core.antt"
    if cmp -s "$work/WasmTest.core.antt" "$work/Tampered.core.antt"; then
      echo "FAIL: tamper sed did not modify WasmTest.core.antt!"
      exit 1
    fi
    if wasmtime run -W exceptions=y --allow-precompiled --dir="$work::/work" \
      "$work/antt-core.cwasm" --kernel new --show WasmTest.invol /work/Tampered.core.antt > "$work/core_neg.out" 2>&1; then
      echo "FAIL: antt-core.wasm accepted tampered core proof!"
      cat "$work/core_neg.out"
      exit 1
    fi
    cat "$work/core_neg.out"

    echo "ALL ANTT WASM32-WASIP1 POSITIVE AND NEGATIVE CONTROLS PASSED!" > "$out"
    cat "$out"
  '';
in { inherit package check; }
