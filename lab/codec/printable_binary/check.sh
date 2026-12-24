#!/usr/bin/env bash
# Reproducible verification & negative-control replay for the Rattle PrintableBinary
# (`pb3b`) crate (Codex P1-4).
#
# Checks:
#   1. Runs `rattle contracts` and `rattle theorem` on `lab/codec/printable_binary`
#      (`src/main.rt`, `specs/Lib.antt`, `proofs/Lib.antt`, `proofs/Invariants.antt`),
#      discharging `rt_ok_all_256`, `roundtrip_256`, `encode_byte_injective`,
#      `decode_one_prefix`, `roundtrip_list`, `encode_list_injective`, truncation/invalid
#      rejection theorems, and all 54 `#![bounded]` functions (including streaming
#      `encode_slice` with O(1) constant stack space + O(n) steps/mem_bytes, and `decode_glyph_slice`).
#   2. Builds and executes the native binary (`rattle build --unproved`, exit 0).
#   3. Runs 4 MFIC negative controls:
#      (a) Corrupting 0x00 mapping in `specs/Lib.antt` MUST fail `rattle theorem`.
#      (b) Switching from O(1)-space loop to O(n) recursion while keeping constant `cost space { 512 }`
#          MUST fail `rattle theorem` with `cost bound violated ... (\`cost space\`)`.
#      (c) Claiming constant O(1) `cost steps { 1024 }` for `encode_slice` MUST fail (`cost steps`).
#      (d) Claiming `cost mem_bytes { 0 }` for `encode_slice` MUST fail (`cost mem_bytes`).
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

echo "=== 2. Proving pb3b theorems (roundtrip_256, decode_one_prefix, roundtrip_list, 55/55 #![bounded] library fns) ==="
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
echo "Negative control 1 caught corrupted spec mapping at proof theorem (exit=$bad_rc)"

echo "=== 5. Negative control 2: O(1) -> O(n) stack space recursion MUST fail constant \`cost space\` ==="
cp "$work/src/main.rt" "$work/main_nonconst_space.rt"
cat >>"$work/main_nonconst_space.rt" <<'EOF'

pub fn encode_rec_bad(rem: usize, b: u8) -> u8
    requires { rem < 1000 }
    cost steps { 512 * rem + 64 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    if rem == 0 {
        b
    } else {
        let g = encode_byte(b);
        g.b0 ^ encode_rec_bad(rem - 1, b)
    }
}
EOF
cp "$work/proofs/Invariants.antt" "$work/Invariants_nonconst.antt"
sed 's/from Rattle.pb3b.crate.given use decode_slice-given, encode_slice-given, main-given/from Rattle.pb3b.crate.given use decode_slice-given, encode_rec_bad-size-type, encode_slice-given, main-given/' \
  "$work/proofs/Invariants.antt" >"$work/Invariants_nonconst.antt"
cat >>"$work/Invariants_nonconst.antt" <<'EOF'

abbrev pub encode_rec_bad-size {𝓁} : encode_rec_bad-size-type {𝓁}
encode_rec_bad-size rem b = rem
EOF
nc2_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.nc2.contracts" \
  "$work/main_nonconst_space.rt" >"$work/nc2_c.log" 2>&1 || nc2_rc=$?
if [[ $nc2_rc -ne 0 ]]; then
  echo "ERROR: NC2 unexpectedly failed during contracts (expected failure at theorem cost space):" >&2
  cat "$work/nc2_c.log" >&2
  exit 1
fi
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only encode_rec_bad \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.nc2.contracts" \
  --antt "Invariants.antt=$work/Invariants_nonconst.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.nc2.theorem" \
  "$work/main_nonconst_space.rt" >"$work/nc2_t.log" 2>&1 || nc2_rc=$?
if [[ $nc2_rc -eq 0 ]] || ! grep -qF 'Prim.Native.Nat.◌≤◌ 600 512' "$work/nc2_t.log" || ! grep -qF 'at `rem` = `1`' "$work/nc2_t.log"; then
  echo "ERROR: NC2 did not fail on \`cost space\` bound violation as expected!" >&2
  cat "$work/nc2_t.log" >&2
  exit 1
fi
echo "Negative control 2 caught O(n) stack space vs constant \`cost space { 512 }\` (counterexample 600 <= 512 at rem=1, exit=$nc2_rc)"

echo "=== 6. Negative control 3: Lying O(1) \`cost steps\` on O(n) \`encode_slice\` MUST fail ==="
sed 's/cost steps { 300 \* (length input.now) + 28 }/cost steps { 1024 }/' "$work/src/main.rt" >"$work/main_bad_steps.rt"
nc3_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.nc3.contracts" \
  "$work/main_bad_steps.rt" >"$work/nc3_c.log" 2>&1 || nc3_rc=$?
if [[ $nc3_rc -ne 0 ]]; then
  echo "ERROR: NC3 unexpectedly failed during contracts:" >&2
  cat "$work/nc3_c.log" >&2
  exit 1
fi
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only encode_slice \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.nc3.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.nc3.theorem" \
  "$work/main_bad_steps.rt" >"$work/nc3_t.log" 2>&1 || nc3_rc=$?
if [[ $nc3_rc -eq 0 ]] || ! grep -qF '1024' "$work/nc3_t.log" || ! grep -qF 'at `native.List.length input.now` = `4`' "$work/nc3_t.log"; then
  echo "ERROR: NC3 did not fail on \`cost steps\` bound violation as expected!" >&2
  cat "$work/nc3_t.log" >&2
  exit 1
fi
echo "Negative control 3 caught O(1) steps lie on O(n) \`encode_slice\` (counterexample len=4 > 1024, exit=$nc3_rc)"

echo "=== 7. Negative control 4: Lying \`cost mem_bytes { 0 }\` on \`encode_slice\` MUST fail ==="
sed 's/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' "$work/src/main.rt" >"$work/main_bad_mem.rt"
nc4_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.nc4.contracts" \
  "$work/main_bad_mem.rt" >"$work/nc4_c.log" 2>&1 || nc4_rc=$?
if [[ $nc4_rc -ne 0 ]]; then
  echo "ERROR: NC4 unexpectedly failed during contracts:" >&2
  cat "$work/nc4_c.log" >&2
  exit 1
fi
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only encode_slice \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.nc4.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.nc4.theorem" \
  "$work/main_bad_mem.rt" >"$work/nc4_t.log" 2>&1 || nc4_rc=$?
if [[ $nc4_rc -eq 0 ]] || ! grep -qF 'cost bound violated for `pb3b::encode_slice` (`cost mem_bytes`)' "$work/nc4_t.log"; then
  echo "ERROR: NC4 did not fail on \`cost mem_bytes\` bound violation as expected!" >&2
  cat "$work/nc4_t.log" >&2
  exit 1
fi
echo "Negative control 4 caught \`cost mem_bytes { 0 }\` lie on \`encode_slice\` (exit=$nc4_rc)"

echo "=== 8. Negative control 5: Lying O(1) \`cost steps\` on O(n) \`decode_slice\` MUST fail ==="
sed 's/cost steps { 1110 \* (length input.now) + 75 }/cost steps { 1024 }/' "$work/src/main.rt" >"$work/main_dec_bad_steps.rt"
nc5_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.nc5.contracts" \
  "$work/main_dec_bad_steps.rt" >"$work/nc5_c.log" 2>&1 || nc5_rc=$?
if [[ $nc5_rc -ne 0 ]]; then
  echo "ERROR: NC5 unexpectedly failed during contracts:" >&2
  cat "$work/nc5_c.log" >&2
  exit 1
fi
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only decode_slice \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.nc5.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.nc5.theorem" \
  "$work/main_dec_bad_steps.rt" >"$work/nc5_t.log" 2>&1 || nc5_rc=$?
if [[ $nc5_rc -eq 0 ]] || ! grep -qF '1024' "$work/nc5_t.log"; then
  echo "ERROR: NC5 did not fail on \`decode_slice\` \`cost steps\` lie!" >&2
  cat "$work/nc5_t.log" >&2
  exit 1
fi
echo "Negative control 5 caught O(1) steps lie on O(n) \`decode_slice\` (exit=$nc5_rc)"

echo "=== 9. Negative control 6: Lying \`cost mem_bytes { 0 }\` on \`decode_slice\` MUST fail ==="
sed '/pub fn decode_slice/,/cost space/ s/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' "$work/src/main.rt" >"$work/main_dec_bad_mem.rt"
nc6_rc=0
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/pb3b.nc6.contracts" \
  "$work/main_dec_bad_mem.rt" >"$work/nc6_c.log" 2>&1 || nc6_rc=$?
if [[ $nc6_rc -ne 0 ]]; then
  echo "ERROR: NC6 unexpectedly failed during contracts:" >&2
  cat "$work/nc6_c.log" >&2
  exit 1
fi
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only decode_slice \
  --crate-name pb3b --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/pb3b.nc6.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/pb3b.nc6.theorem" \
  "$work/main_dec_bad_mem.rt" >"$work/nc6_t.log" 2>&1 || nc6_rc=$?
if [[ $nc6_rc -eq 0 ]] || ! grep -qF 'cost bound violated for `pb3b::decode_slice` (`cost mem_bytes`)' "$work/nc6_t.log"; then
  echo "ERROR: NC6 did not fail on \`decode_slice\` \`cost mem_bytes\` lie!" >&2
  cat "$work/nc6_t.log" >&2
  exit 1
fi
echo "Negative control 6 caught \`cost mem_bytes { 0 }\` lie on \`decode_slice\` (exit=$nc6_rc)"
