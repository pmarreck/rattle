#!/usr/bin/env bash
# Reproducible verification & negative-control replay for the Rattle PrintableBinary
# (`pb3b`) crate (Codex P1-4).
#
# Checks:
#   1. Runs `rattle contracts` and `rattle theorem` on `lab/codec/printable_binary`
#      (`src/main.rt`, `specs/Lib.antt`, `proofs/Lib.antt`, `proofs/Invariants.antt`),
#      discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`,
#      `roundtrip_byte-returns-clause-roundtrips`, and all 52 `#![bounded]` leaves.
#   2. Builds and executes the native binary (`rattle build --unproved`, exit 0).
#   3. Runs an MFIC negative control: mutating one mapping in `specs/Lib.antt`
#      (`0x00`: `(194, 183, 0, 2)` -> `(194, 184, 0, 2)`) MUST fail `rattle theorem`.
set -euo pipefail
set +f

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
RATTLE="${RATTLE:-$(command -v rattle || echo "$root/rattle/build/rattle")}"
RF="${RATTLE_LOGIC_RUNFILES:-$root/rattle/bazel-bin/tests/prover/bounded_test.sh.runfiles/_main}"
CHECKED_LOGIC="${RATTLE_CHECKED_LOGIC:-$root/rattle/bazel-bin/bazel/checked_linux_logic}"
LOGIC_HASHES="${RATTLE_LOGIC_HASHES:-$root/rattle/bazel-bin/bazel/linux_logic.hashes}"
CORE_DIR="${RATTLE_CORE_DIR:-$root/rattle/bazel-bin/library/core}"
CORE_SRC="${MIR_CORE:-$root/rattle/library/core}"

[[ -x "$RATTLE" ]] || { echo "rattle executable not found at $RATTLE" >&2; exit 1; }
[[ -d "$RF" && -d "$CHECKED_LOGIC" && -f "$LOGIC_HASHES" && -f "$CORE_DIR/core.contracts" ]] || {
  echo "Missing Bazel checked logic artifacts; run 'bazel test --jobs=4 //tests/prover:bounded_test' in rattle/ first." >&2
  exit 1
}

LOGIC_ARGS=(
  --checked-logic "$CHECKED_LOGIC"
  --logic-hashes "$LOGIC_HASHES"
  --logic "std=$RF/antt/lib/src"
  --logic "native=$RF/antt/lib/native/src"
  --logic "collections=$RF/antt/port/collections/src"
  --logic "seplogic=$RF/antt/port/seplogic/src"
  --logic "RattleIntegers=$RF/logic/semantics/integers/src"
  --logic "RattleTrees=$RF/logic/semantics/trees/src"
  --logic "RattleIeee=$RF/logic/semantics/ieee/src"
  --logic "RattleLanguage=$RF/logic/semantics/language/src"
  --logic "RattleTypeCheck=$RF/logic/guarantees/typecheck/src"
  --logic "RattleMemory=$RF/logic/semantics/memory/src"
  --logic "RattleDenotation=$RF/logic/semantics/denotation/src"
  --logic "RattleMachine=$RF/logic/semantics/machine/src"
  --logic "RattleGuarantees=$RF/logic/guarantees/src"
  --logic "RattleLinuxInputs=$RF/logic/linux/inputs/src"
  --logic "RattleAssembly=$RF/logic/assembly/src"
  --logic "RattleRoutines=$RF/logic/routines/src"
  --logic "RattleCallTable=$RF/../+call_table+call_table/src"
  --logic "RattleLinux=$RF/logic/linux/calls/src"
  --logic "RattleAssertions=$RF/logic/assertions/src"
  --logic "RattleTriples=$RF/logic/triples/src"
  --logic "RattleOwnership=$RF/logic/ownership/src"
  --logic "RattleSpecs=$RF/logic/specs/src"
  --logic "RattleLinuxSignatures=$RF/logic/linux/signatures/src"
  --logic "RattleDescriptions=$RF/logic/descriptions/src"
  --logic "RattleGenerated=$RF/logic/generated/src"
  --logic "RattleSep=$RF/logic/sep/src"
  --logic "RattleTypes=$RF/logic/types/src"
  --logic "RattleContracts=$RF/logic/contracts/src"
  --logic "RattleStatements=$RF/logic/statements/src"
  --logic "RattleCoroutines=$RF/logic/coroutines/src"
  --logic "RattleTyping=$RF/logic/typing/src"
  --logic "RattleFutures=$RF/logic/futures/src"
  --logic "RattleGlue=$RF/logic/glue/src"
  --logic "reals=$RF/antt/lib/reals/src"
  --logic "RattleFloats=$RF/logic/floats/src"
  --logic "RattleForeign=$RF/logic/foreign/src"
  --logic "RattleSwapping=$RF/logic/swapping/src"
  --logic "text=$RF/antt/lib/native-text/src"
  --logic "RattleChecker=$RF/logic/checker/src"
  --logic "RattleLinuxDescriptors=$RF/logic/linux/descriptors/src"
  --logic "RattleReordering=$RF/logic/reordering/src"
  --logic "RattleLinuxHost=$RF/logic/linux/host/src"
)

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

cp -r "$here/src" "$here/specs" "$here/proofs" "$work/"

echo "=== 1. Checking pb3b contracts ==="
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.contracts" \
  "$work/src/main.rt"

echo "=== 2. Proving pb3b theorems (roundtrip_256, encode_byte_injective, 52 #![bounded] leaves) ==="
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.theorem" \
  "$work/src/main.rt"

echo "=== 3. Building & executing pb3b native self-check binary ==="
"$RATTLE" build --unproved --threads 8 \
  --crate-name pb3b --library-crates core \
  --output "$work/pb3b" \
  "core=$CORE_DIR/core.rti" \
  "pb3b=$work/src/main.rt,core"
"$work/pb3b"
echo "pb3b runtime self-check exited 0"

echo "=== 4. Negative control: corrupting 0x00 mapping in specs/Lib.antt MUST fail theorem ==="
cp -r "$work/specs" "$work/specs_bad"
sed 's/(194, 183, 0, 2)/(194, 184, 0, 2)/' "$work/specs/Lib.antt" >"$work/specs_bad/Lib.antt"
if cmp -s "$work/specs/Lib.antt" "$work/specs_bad/Lib.antt"; then
  echo "Mutation failed to modify specs/Lib.antt" >&2
  exit 1
fi
bad_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs_bad/Lib.antt" \
  --output "$work/pb3b.bad.contracts" \
  "$work/src/main.rt" >"$work/bad_c.log" 2>&1 || bad_rc=$?
if [[ $bad_rc -eq 0 ]]; then
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
    --crate-name pb3b --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --contracts "$work/pb3b.bad.contracts" \
    --antt "Invariants.antt=$work/proofs/Invariants.antt" \
    --antt "Lib.antt=$work/proofs/Lib.antt" \
    --output "$work/pb3b.bad.theorem" \
    "$work/src/main.rt" >"$work/bad_t.log" 2>&1 || bad_rc=$?
fi
if [[ $bad_rc -eq 0 ]]; then
  echo "ERROR: corrupted specs/Lib.antt was unexpectedly admitted!" >&2
  exit 1
fi
if ! grep -Eq "encode_byte|enc_hi_0|roundtrip|all_rt_256_holds|TypeMismatch" "$work/bad_t.log" "$work/bad_c.log" 2>/dev/null; then
  echo "ERROR: negative control failed for an unexpected reason (not a proof/spec mismatch)!" >&2
  cat "$work/bad_c.log" "$work/bad_t.log" 2>/dev/null || true
  exit 1
fi
echo "Negative control caught corrupted spec mapping at proof theorem (exit=$bad_rc)"
