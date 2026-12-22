# Standalone checker only. Keep Rattle's x86 bootstrap and allocator separate.
{ pkgs }:
let
  inherit (pkgs) lib;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  host = if darwin then "aarch64-apple-darwin" else "aarch64-unknown-linux-gnu";
  target = if darwin then host else "aarch64-unknown-linux-musl";
  nightly = "2026-08-15";
  component = triple: name: sha256: pkgs.fetchurl {
    url = "https://static.rust-lang.org/dist/${nightly}/${name}-nightly-${triple}.tar.xz";
    inherit sha256;
  };
  # From the nightly channel manifest for antt/rust-toolchain.toml.
  tools = if darwin then [
    (component host "cargo" "fb7295c093b9cb26743a4bf8552cf8709196708f254a4e8108a9ffdb0a34f7a8")
    (component host "rustc" "79cd9dbf1f8b4bc4d643282872505d3f619ab840dc2f552346ab7792daaf77e1")
    (component host "rust-std" "a756efaca1b00da00ffe16f8efe3e56b55cc4fc812903fa5cd0eb713d759f498")
  ] else [
    (component host "cargo" "2dab7500df5dff33dcb6adf9264fdeacc8b6a11291b0a63c69d8233fe9a42377")
    (component host "rustc" "7355fb87f4ede4c5c4c60d2e1ddc0978017a10136bac8648fb37af2bc110fbad")
    (component host "rust-std" "adc8408de8d38862091e164575fa8e4eaee6345c16a7415bd74a6bf33a79e349")
    (component target "rust-std" "8fbe69457612b753e265f1fef7493b5628ac635cbba6cc9fb43453ffa57ad560")
  ];
  rust = pkgs.stdenv.mkDerivation {
    name = "rust-nightly-${nightly}";
    dontUnpack = true;
    dontStrip = true;
    nativeBuildInputs = lib.optional (!darwin) pkgs.autoPatchelfHook;
    buildInputs = lib.optionals (!darwin) [ pkgs.stdenv.cc.cc.lib pkgs.zlib ];
    installPhase = ''
      for src in ${lib.escapeShellArgs tools}; do
        dir=$(mktemp -d)
        tar xf "$src" -C "$dir" --strip-components=1
        bash "$dir/install.sh" --prefix="$out" --disable-ldconfig
      done
    '' + lib.optionalString darwin ''
      # The nightly bundles LLVM under lib/, but rust-objcopy searches
      # next to the target libraries via @rpath. Keep this fix tool-local.
      ln -s ../../../libLLVM.dylib "$out/lib/rustlib/${host}/lib/libLLVM.dylib"
      "$out/lib/rustlib/${host}/bin/rust-objcopy" --version
    '';
  };
  vendor = pkgs.rustPlatform.importCargoLock { lockFile = ../antt/Cargo.lock; };
  muslCC = "${pkgs.pkgsStatic.stdenv.cc}/bin/aarch64-unknown-linux-musl-cc";
  antt = pkgs.stdenv.mkDerivation {
    name = "antt-standalone";
    src = lib.fileset.toSource {
      root = ../.;
      fileset = (import ./sources.nix { inherit lib; }).cargo;
    };
    nativeBuildInputs = [ rust pkgs.file ];
    # Do not retain all vendored sources through Rust panic locations.
    RUSTFLAGS = "--remap-path-prefix=${vendor}=vendor";
    disallowedReferences = [ vendor ];
    dontPatchELF = !darwin;
    dontConfigure = true;
    dontStrip = true;
    buildPhase = ''
      cd antt
      export HOME="$TMPDIR/home" CARGO_HOME="$TMPDIR/cargo-home"
      mkdir -p "$HOME" "$CARGO_HOME"
      cat > "$CARGO_HOME/config.toml" <<CONFIG
      [source.crates-io]
      replace-with = "vendored"
      [source.vendored]
      directory = "${vendor}"
      CONFIG
      ${lib.optionalString (!darwin) ''
        export CC_aarch64_unknown_linux_musl=${muslCC}
        export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_MUSL_LINKER=${muslCC}
      ''}
      rustc -vV
      rustc --target ${target} --print cfg | grep '^target_feature'
      cargo build --frozen --jobs 2 --release -p antt --target ${target}
    '';
    installPhase = ''
      install -Dm755 target/${target}/release/antt "$out/bin/antt"
      file "$out/bin/antt" | tee format
      ${if darwin then ''
        grep 'Mach-O 64-bit arm64 executable' format
      '' else ''
        grep 'ELF 64-bit LSB.*ARM aarch64.*static' format
      ''}
    '';
    meta.mainProgram = "antt";
  };
  units = import ./units.nix {
    inherit pkgs;
    bootstrap = { inherit antt; };
    lua = pkgs.luajit;
    experiments = {};
    profiler = null;
  };
in {
  packages = { inherit antt; default = antt; };
  checks = {
    inherit (units.checks) proofs domain rules arm64-codegen x64-codegen runs storage native-byte;
    hardening = import ./hardening.nix { inherit pkgs antt; };
    simd = import ./arm-simd.nix { inherit pkgs; };
    arm64 = import ./arm64.nix {
      inherit pkgs antt;
      runsFiles = units.files.runs;
      nativeByteFiles = units.files.native-byte;
    };
  };
}
