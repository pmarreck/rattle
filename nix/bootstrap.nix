{ pkgs, sources ? import ./sources.nix { inherit (pkgs) lib; }, seed ? null }:
let
  inherit (pkgs) lib;
  # Use upstream's dated Rust distribution, including its own musl linker.
  component = name: sha256: pkgs.fetchurl {
    url = "https://static.rust-lang.org/dist/2026-08-15/${name}-nightly-x86_64-unknown-linux-gnu.tar.gz";
    inherit sha256;
  };
  tools = [
    (component "cargo" "a00f701da31271c4fd1e1f1beb4a5b1fce24d734a7533cefacb347772ccfcf40")
    (component "rustc" "c55dd47911d44fb0f14f4aafcbfed83489e6bb5ca3849adc9a1a8d6cadb2dca0")
    (component "rust-std" "a35feec0624e680018e80408fd5dede4d434ba871b436cfe7a23dd6c7e36fbd0")
    (pkgs.fetchurl {
      url = "https://static.rust-lang.org/dist/2026-08-15/rust-std-nightly-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "db871c34163ee342e34bafc725cd19fe8a081d7a6cc553dd1e3a1ada5e9d83a5";
    })
  ];
  rust = pkgs.stdenv.mkDerivation {
    name = "rust-nightly-2026-08-15";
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
  common = {
    nativeBuildInputs = [ rust pkgs.time ];
    dontConfigure = true;
    dontStrip = true;
    preferLocalBuild = true;
    CARGO_NET_OFFLINE = "true";
    preBuild = ''
      req_cores="''${NIX_BUILD_CORES:-2}"
      if [[ "$req_cores" -le 0 ]]; then req_cores=$(nproc); fi
      max_cores=$(nproc)
      if [[ "$req_cores" -gt "$max_cores" ]]; then req_cores=$max_cores; fi
      fit=$(awk '/^MemAvailable/ { print ($2 < 2.5e6 ? 1 : int($2 / 2.5e6)) }' /proc/meminfo 2>/dev/null || echo "$req_cores")
      export JOBS=$(( req_cores < fit ? req_cores : fit ))
      export CARGO_BUILD_JOBS="$req_cores"
      export HOME="$TMPDIR/home" CARGO_HOME="$TMPDIR/cargo-home"
      mkdir -p "$HOME" "$CARGO_HOME"
      cat > "$CARGO_HOME/config.toml" <<CONFIG
      [source.crates-io]
      replace-with = "vendored"
      [source.vendored]
      directory = "${vendor}"
      [build]
      jobs = $CARGO_BUILD_JOBS
      CONFIG
      cd rattle
      patchShebangs bootstrap bazel
      if [[ -d compiler ]]; then patchShebangs reference compiler; fi
      source bootstrap/steps.sh
      export ANTT_CACHE_DIR=$PWD/build/proof-cache
    '';
  };
  antt = pkgs.stdenv.mkDerivation (common // {
    name = "antt-rattle";
    src = sources.checker;
    buildPhase = ''
      runHook preBuild
      time build_antt
    '';
    installPhase = "install -D build/cargo/release/antt $out/bin/antt";
  });
  # Regenerate small sources in each sandbox. Never export a mutable proof cache.
  stage = number: previous: commands: install: pkgs.stdenv.mkDerivation (common // {
    name = "rattle-${lib.optionalString (seed != null) "dev-"}stage${toString number}";
    src = sources.stage number;
    buildPhase = ''
      runHook preBuild
      set -euo pipefail
      export PATH=${antt}/bin:$PATH
      mkdir -p build/stage${toString number}
      generate_sources
      # Bound background object/body jobs to $JOBS (dynamically sized from NIX_BUILD_CORES
      # and MemAvailable) while preserving crate exit status and interface ordering.
      substituteInPlace bootstrap/steps.sh \
        --replace-fail 'jobs+=($!)' 'jobs+=($!); [ ''${#jobs[@]} -lt "$JOBS" ] || { wait "''${jobs[0]}"; jobs=("''${jobs[@]:1}"); }' \
        --replace-fail '$(nproc)' '"$JOBS"'
      source bootstrap/steps.sh
      export ANTT_CACHE_DIR=$PWD/build/proof-cache
      prev=${previous}
      dest=build/stage${toString number}
      start_stage() {
        ${commands}
      }
      time start_stage
    '';
    installPhase = ''
      mkdir -p "$out"
      ${install}
    '';
  });
  stage1 = stage 1 antt ''
    bootstrap/mounts/generate.sh
    ${if seed == null then ''compile_with_antt "$dest/bootstrap"'' else ''
      echo "${seed.hash}  ${seed.binary}" | sha256sum -c -
      compile "${seed.binary}" "$dest" compiler/cli/bootstrap
      link "${seed.binary}" "$dest" bootstrap
    ''}
  '' ''install "$dest/bootstrap" "$out/bootstrap"'';
  stage2 = stage 2 stage1 ''
    compile_with_prover "$prev/bootstrap" "$dest"
    build_image
    link "$prev/bootstrap" "$dest" rattle --image "$image"
  '' ''
    install "$dest/rattle" "$out/rattle"
    install "$image" "$out/image"
  '';
  optimize = n: prev: stage n prev ''
    optimize "$prev/rattle" "$dest" ${lib.optionalString (n > 3) "-O3 --profile compiler/cli/rattle/profile.txt"}
    link "$prev/rattle" "$dest" rattle --image ${stage2}/image
  '' (if n == 5 then ''
    diff --recursive --brief "$prev" "$dest"
    install -D "$dest/rattle" "$out/bin/rattle"
    sha256sum "$out/bin/rattle"
  '' else if n == 4 then ''
    cp -r "$dest/." "$out/"
  '' else ''install "$dest/rattle" "$out/rattle"'');
  stage3 = optimize 3 stage2;
  stage4 = optimize 4 stage3;
  rattle = optimize 5 stage4;
in { inherit antt stage1 stage2 stage3 stage4 rattle; }
