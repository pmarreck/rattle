#!/usr/bin/env bash
# Reproducible verification & MFIC negative-control replay for `lab/codec/zlib/`
# (parts of RFC 1950, 1951 and 1952: 13 total library functions with cost limits, and an unbounded self-test).
set -euo pipefail
set +f

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
RATTLE="${RATTLE:-$(command -v rattle || echo "$root/rattle/build/rattle")}"
RF="${RATTLE_LOGIC_RUNFILES:-$root/rattle/bazel-bin/tests/prover/bounded_test.sh.runfiles/_main}"
CHECKED_LOGIC="${RATTLE_CHECKED_LOGIC:-$root/rattle/bazel-bin/bazel/checked_linux_logic}"
LOGIC_HASHES="${RATTLE_LOGIC_HASHES:-$root/rattle/bazel-bin/bazel/linux_logic.hashes}"
CORE_DIR="${RATTLE_CORE_DIR:-$root/rattle/bazel-bin/library/core}"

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

echo "=== 1. Checking zlib_bounded contracts ==="
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name zlib_bounded --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$work/specs/Lib.antt" \
  --output "$work/zlib_bounded.contracts" \
  "$work/src/main.rt"

echo "=== 2. Proving zlib_bounded theorems (all 13 library fns #![total] + #![bounded]) ==="
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name zlib_bounded --library-crates core \
  --interface "$CORE_DIR/core.rti" \
  --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/zlib_bounded.contracts" \
  --antt "Invariants.antt=$work/proofs/Invariants.antt" \
  --antt "Lib.antt=$work/proofs/Lib.antt" \
  --output "$work/zlib_bounded.theorem" \
  "$work/src/main.rt"

echo "=== 3. Building & executing zlib_bounded native self-check binary ==="
"$RATTLE" build --unproved --threads 8 \
  --crate-name zlib_bounded --library-crates core \
  --output "$work/zlib_bounded" \
  "core=$CORE_DIR/core.rti" \
  "zlib_bounded=$work/src/main.rt,core"
"$work/zlib_bounded"
echo "zlib_bounded runtime self-check exited 0 (Wikipedia Adler-32, 123456789 CRC-32, stored-block roundtrip, real libz.so Fixed-Huffman + LZ77 + RLE decompression & zip-bomb/corruption rejection)"

run_nc() {
  local label=$1 rt=$2 inv=$3 only=$4 needle=$5
  local rc=0
  "$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
    --crate-name zlib_bounded --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --antt "Lib.antt=$work/specs/Lib.antt" \
    --output "$work/$label.contracts" \
    "$rt" >"$work/$label.c.log" 2>&1 || rc=$?
  if [[ $rc -ne 0 ]]; then
    echo "ERROR: $label unexpectedly failed during contracts:" >&2
    cat "$work/$label.c.log" >&2
    exit 1
  fi
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 --trial --only "$only" \
    --crate-name zlib_bounded --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --contracts "$work/$label.contracts" \
    --antt "Invariants.antt=$inv" \
    --antt "Lib.antt=$work/proofs/Lib.antt" \
    --output "$work/$label.theorem" \
    "$rt" >"$work/$label.t.log" 2>&1 || rc=$?
  if [[ $rc -eq 0 ]] || ! grep -qF -- "$needle" "$work/$label.t.log"; then
    echo "ERROR: $label did not fail with expected diagnostic '$needle':" >&2
    cat "$work/$label.t.log" >&2
    exit 1
  fi
  echo "Negative control PASS: $label (caught with '$needle', exit=$rc)"
}

echo "=== 4. MFIC Negative Controls (7 functional & resource-bound mutations) ==="
# NC1: Corrupt RFC 1950 Adler-32 modulus 65521 -> 65520
sed 's/s1 = (s1 + (bytes\[i\] as u32)) % 65521;/s1 = (s1 + (bytes[i] as u32)) % 65520;/' \
  "$work/src/main.rt" >"$work/nc1.rt"
run_nc nc1_adler_modulus "$work/nc1.rt" "$work/proofs/Invariants.antt" adler32 '% 65521'

# NC2: Corrupt RFC 1952 CRC-32 polynomial 0xEDB88320 -> 0xEDB88321
sed 's/0xEDB88320/0xEDB88321/' "$work/src/main.rt" >"$work/nc2.rt"
run_nc nc2_crc32_poly "$work/nc2.rt" "$work/proofs/Invariants.antt" crc32 '3988292384'

# NC3: Switch O(1)-space loop to O(n) recursion under constant `cost space { 256 }`
cp "$work/src/main.rt" "$work/nc3.rt"
cat >>"$work/nc3.rt" <<'EOF'

pub fn adler_rec_bad(rem: usize, s1: u32) -> u32
    requires { rem < 1000 }
    cost steps { 128 * rem + 64 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    if rem == 0 {
        s1
    } else {
        let r = adler_rec_bad(rem - 1, s1);
        (r + 1) % 65521
    }
}
EOF
sed 's/adler32-given,/adler32-given, adler_rec_bad-size-type,/' \
  "$work/proofs/Invariants.antt" >"$work/nc3_inv.antt"
cat >>"$work/nc3_inv.antt" <<'EOF'

abbrev pub adler_rec_bad-size {𝓁} : adler_rec_bad-size-type {𝓁}
adler_rec_bad-size rem s1 = rem
EOF
run_nc nc3_nonconst_space "$work/nc3.rt" "$work/nc3_inv.antt" adler_rec_bad 'at `rem` = `1`'

# NC4: Lie with constant `cost steps { 256 }` on O(n) `adler32`
sed 's/cost steps { 48 \* (length bytes.now) + 48 }/cost steps { 256 }/' \
  "$work/src/main.rt" >"$work/nc4.rt"
run_nc nc4_const_steps_lie "$work/nc4.rt" "$work/proofs/Invariants.antt" adler32 '256'

# NC5: Lie with `cost mem_bytes { 0 }` on `adler32`
sed 's/cost mem_bytes { length bytes.now }/cost mem_bytes { 0 }/' \
  "$work/src/main.rt" >"$work/nc5.rt"
run_nc nc5_zero_mem_bytes_lie "$work/nc5.rt" "$work/proofs/Invariants.antt" adler32 'cost bound violated for `zlib_bounded::adler32` (`cost mem_bytes`)'

# NC6: Lie with constant `cost steps { 1000 }` on O(max_out) `zlib_decompress_fixed` (zip-bomb ceiling!)
sed 's/cost steps { 18000 \* max_out + 4096 }/cost steps { 1000 }/' \
  "$work/src/main.rt" >"$work/nc6.rt"
run_nc nc6_fixed_const_steps_lie "$work/nc6.rt" "$work/proofs/Invariants.antt" zlib_decompress_fixed 'at `max_out` = `1`'

# NC7: Lie with undersized `cost space { 128 }` on `zlib_decompress_fixed`
sed 's/cost space { 1216 }/cost space { 128 }/' \
  "$work/src/main.rt" >"$work/nc7.rt"
run_nc nc7_fixed_space_lie "$work/nc7.rt" "$work/proofs/Invariants.antt" zlib_decompress_fixed '128'
