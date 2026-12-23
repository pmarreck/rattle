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
      (root + "/lab/backend/arm64/proofs/src/MemExamples.antt")
      (root + "/lab/backend/arm64/proofs/src/SingleFrame.antt")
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

  # 5. Canonical 16-byte cross-check against AnTT `MemExamples.antt` + `SingleFrame.antt` (P1-5):
  #    Verify Lean and AnTT assert the EXACT same 16 output bytes and XOR result (32).
  grep -Fq '7, 10, 13, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52' \
    ${arm64Src}/lab/backend/arm64/proofs/src/MemExamples.antt
  grep -Fq '7, 10, 13, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52' \
    "$TMPDIR/arm64/test/A64Test/Machine.lean"
  grep -Fq '≡ 32' ${arm64Src}/lab/backend/arm64/proofs/src/SingleFrame.antt
  grep -Fq 'some 32,' "$TMPDIR/arm64/test/A64Test/Machine.lean"
  echo "Verified Lean 4.33.1 and AnTT share exact 16-byte fill_and_xor fixture (XOR=32, 16/16 bytes)"

  # 6. Live mutation negative controls:
  #    (a) Deliberate disagreement (mutating `addImm x1 x1 7` -> `8`) MUST fail `fill_and_xor_agrees_with_antt`!
  cp "$TMPDIR/arm64/test/A64Test/Machine.lean" "$TMPDIR/Machine.lean.orig"
  sed -i 's/\.addImm x1 x1 7/.addImm x1 x1 8/' "$TMPDIR/arm64/test/A64Test/Machine.lean"
  if (cd "$TMPDIR/arm64" && lake build) > "$TMPDIR/mut_disagree.log" 2>&1; then
    echo "ERROR: A64Test failed to reject 16-byte fill_and_xor disagreement mutation!" >&2
    exit 1
  fi
  echo "Rejected 16-byte fill_and_xor model-disagreement mutation in A64Test"
  mv "$TMPDIR/Machine.lean.orig" "$TMPDIR/arm64/test/A64Test/Machine.lean"

  #    (b) Weakening unmapped readByte to return `some 0` MUST fail A64Test!
  sed -i 's/if !m.isMapped addr then/if false \&\& !m.isMapped addr then/' "$TMPDIR/arm64/A64/Machine.lean"
  if (cd "$TMPDIR/arm64" && lake build) > "$TMPDIR/mut.log" 2>&1; then
    echo "ERROR: A64Test failed to reject silent-zero unmapped memory mutation!" >&2
    exit 1
  fi
  echo "Rejected silent-zero unmapped memory mutation in A64Test"

  touch "$out"
''
