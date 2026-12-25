{ pkgs, sources ? import ./sources.nix { inherit (pkgs) lib; } }:
let
  lean = pkgs.stdenv.mkDerivation {
    name = "lean-4.33.1";
    src = pkgs.fetchurl {
      url = "https://github.com/leanprover/lean4/releases/download/v4.33.1/lean-4.33.1-linux.tar.zst";
      sha256 = "890afd185370f85666025b883914ab4f4b339136f8c96167b69cfb62aecaf235";
    };
    nativeBuildInputs = [ pkgs.zstd pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib pkgs.zlib pkgs.gmp pkgs.libuv ];
    dontStrip = true;
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      mkdir -p "$out"
      mv bin lib include share src "$out/"
    '';
  };
  lakeBuild = pkgs.stdenv.mkDerivation {
    name = "x86-model-demo";
    src = sources.lean;
    nativeBuildInputs = [ lean ];
    LEAN_NUM_THREADS = "2";
    preferLocalBuild = true;
    dontStrip = true;
    buildPhase = ''
      export HOME="$TMPDIR" LEAN_SYSROOT=${lean}
      time lake build
    '';
    installPhase = ''
      install -D x86-run/.lake/build/bin/x86-run "$out/bin/x86-run"
      install -D x86-demo/.lake/build/bin/compile "$out/bin/compile"
    '';
  };
  # Lake emits an FHS interpreter. Keep packaging separate so changes here
  # can be checked without recompiling the model.
  x86 = pkgs.runCommand "x86-model-tools" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
    for tool in compile x86-run; do
      install -Dm755 "${lakeBuild}/bin/$tool" "$out/bin/$tool"
      patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} "$out/bin/$tool"
    done
  '';
  # The launcher contains a ZIP, a JDK and Linux helpers with fixed ELF paths.
  launcher = pkgs.fetchurl {
    url = "https://releases.bazel.build/9.3.1/release/bazel-9.3.1-linux-x86_64";
    sha256 = "7f775b54bbec487efaf0f49ccda1d2ed02cd34f582edfdd6aeeec76e39ef585c";
  };
  executable = pkgs.runCommand "bazel-launcher" {} ''install -Dm755 ${launcher} "$out"'';
  bazel = pkgs.buildFHSEnv {
    name = "bazel";
    targetPkgs = p: with p; [
      bash coreutils gawk gcc gnugrep gnused findutils diffutils which
      unzip zip gnutar gzip patch file zlib util-linux
      glibc.static # for the tests that link static executables
    ];
    runScript = "${executable}";
  };
in { inherit x86 bazel lean; }
