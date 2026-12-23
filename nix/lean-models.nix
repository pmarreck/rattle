# Pure offline Nix verification and trust audit for the Lean 4.33.1 `wasm32`
# and hardened `arm64` reference models (zero external deps, zero Python).
{ pkgs, lean, root ? ../. }:
let
  inherit (pkgs) lib;
  wasmSrc = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/wasm-model/wasm/lean")
    ];
  };
  arm64Src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/arm64-model/lean")
    ];
  };
in pkgs.runCommand "rattle-lean-models" {
  nativeBuildInputs = [ lean pkgs.bash pkgs.coreutils pkgs.findutils pkgs.gnugrep pkgs.gnused pkgs.perl ];
  LEAN_NUM_THREADS = "2";
  preferLocalBuild = true;
} ''
  set -euo pipefail
  export HOME="$TMPDIR/home"
  export LEAN_SYSROOT=${lean}
  mkdir -p "$HOME" "$TMPDIR/wasm" "$TMPDIR/arm64"

  cp -r ${wasmSrc}/wasm-model/wasm/lean/. "$TMPDIR/wasm/"
  cp -r ${arm64Src}/arm64-model/lean/. "$TMPDIR/arm64/"
  chmod -R u+w "$TMPDIR/wasm" "$TMPDIR/arm64"

  # 1. Source trust scan (strip Lean block/line comments first):
  #    zero sorry, admit, axiom, unsafe, partial, native_decide, implemented_by, extern.
  for dir in "$TMPDIR/wasm" "$TMPDIR/arm64"; do
    while IFS= read -r f; do
      if perl -0777 -pe 's{/-.*?-/\s*}{ }gs; s{--[^\n]*}{}g;' "$f" | \
          grep -nE '(^|[^A-Za-z0-9_])(sorry|admit|axiom|unsafe|partial|native_decide|implemented_by|extern)([^A-Za-z0-9_]|$)'; then
        echo "Forbidden trust escape found in Lean model: $f" >&2
        exit 1
      fi
    done < <(find "$dir" -name '*.lean' | sort)
  done

  # 2. Build & kernel-check core wasm32 reference model + WasmTest (by decide).
  echo "=== Building Lean 4.33.1 wasm32 model (Wasm + WasmTest) ==="
  (cd "$TMPDIR/wasm" && lake build)

  # 3. Build & kernel-check hardened AArch64 reference model + A64Test (by decide).
  echo "=== Building Lean 4.33.1 hardened AArch64 model (A64 + A64Test) ==="
  (cd "$TMPDIR/arm64" && lake build)

  # 4. --trust=0 + #print axioms audit on headline theorems in both models.
  cat > "$TMPDIR/arm64/Audit.lean" <<'EOF'
import A64Test.Machine
#print axioms A64Test.unmapped_ldr_faults
#print axioms A64Test.unaligned_sp_stp_faults
#print axioms A64Test.x18_access_faults
#print axioms A64Test.fill_and_xor_agrees_with_antt
EOF
  (cd "$TMPDIR/arm64" && LEAN_PATH=.lake/build/lib/lean lean --trust=0 Audit.lean) | tee "$TMPDIR/arm64_axioms.log"
  if grep -E 'sorryAx|native_decide' "$TMPDIR/arm64_axioms.log"; then
    echo "Unexpected axiom in A64Test!" >&2
    exit 1
  fi

  cat > "$TMPDIR/wasm/Audit.lean" <<'EOF'
import WasmTest.Execute
#print axioms WasmTest.execFac5
#print axioms WasmTest.execLoopSum10
#print axioms WasmTest.execMemOOBTrap
EOF
  (cd "$TMPDIR/wasm" && LEAN_PATH=.lake/build/lib/lean lean --trust=0 Audit.lean) | tee "$TMPDIR/wasm_axioms.log"
  if grep -E 'sorryAx|native_decide' "$TMPDIR/wasm_axioms.log"; then
    echo "Unexpected axiom in WasmTest!" >&2
    exit 1
  fi

  # 5. Live mutation negative control: weakening unmapped readByte to return `some 0` MUST fail A64Test!
  sed -i 's/if !m.isMapped addr then/if false \&\& !m.isMapped addr then/' "$TMPDIR/arm64/A64/Machine.lean"
  if (cd "$TMPDIR/arm64" && lake build) > "$TMPDIR/mut.log" 2>&1; then
    echo "ERROR: A64Test failed to reject silent-zero unmapped memory mutation!" >&2
    exit 1
  fi
  echo "Rejected silent-zero unmapped memory mutation in A64Test"

  touch "$out"
''
