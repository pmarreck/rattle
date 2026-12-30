#!/usr/bin/env bash
# Cost checker examples. Work on the full codec in rattle/examples/zlib/
# Replay all 13 library proofs, the separate native self-test and seven refusals.
set -euo pipefail
set +f

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
# shellcheck source=lab/codec/printable_binary/logic.sh
source "$here/../printable_binary/logic.sh"

if [[ ${1:-} == --cost-report && -n ${2:-} ]]; then
  work=$2
  mkdir -- "$work"
else
  work=$(mktemp -d)
  trap 'rm -rf -- "${work:?}"' EXIT
fi

cp -r "$here/src" "$here/specs" "$here/proofs" "$work/"

tracking=(--untracked --threads 8)
if [[ ${1:-} == --cost-report ]]; then tracking=(--threads 2); fi
prove() {
  echo "=== 1. Checking codec_cost_tests contracts ==="
  "$RATTLE" contracts "${LOGIC_ARGS[@]}" "${tracking[@]}" \
    --crate-name codec_cost_tests --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --antt "Lib.antt=$work/specs/Lib.antt" \
    --output "$work/codec_cost_tests.contracts" \
    "$work/src/main.rt"

  echo "=== 2. Proving codec_cost_tests theorems (all 13 library fns #![total] + #![bounded]) ==="
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" "${tracking[@]}" \
    --crate-name codec_cost_tests --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --contracts "$work/codec_cost_tests.contracts" \
    --antt "Invariants.antt=$work/proofs/Invariants.antt" \
    --antt "Lib.antt=$work/proofs/Lib.antt" \
    --output "$work/codec_cost_tests.theorem" \
    "$work/src/main.rt"
}
if [[ ${1:-} == --cost-report ]]; then
  prove >&2
  "$RATTLE" typing "${LOGIC_ARGS[@]}" --threads 2 --crate-name codec_cost_tests \
    --contracts "$CORE_DIR/core.contracts" --output "$work/codec_cost_tests.typing" "$work/codec_cost_tests.theorem"
  "$RATTLE" verdict "${LOGIC_ARGS[@]}" --threads 2 --crate-name codec_cost_tests --mir --cost-report \
    --output "$work/codec_cost_tests.verdict" "$CORE_DIR/core.theorem" "$work/codec_cost_tests.theorem"
  exit 0
fi
prove

echo "=== 3. Building & executing codec_cost_tests native self-check binary ==="
"$RATTLE" build --unproved --threads 8 \
  --crate-name codec_cost_tests --library-crates core \
  --output "$work/codec_cost_tests" \
  "core=$CORE_DIR/core.rti" \
  "codec_cost_tests=$work/src/main.rt,core"
"$work/codec_cost_tests"
echo "codec_cost_tests runtime self-check exited 0 (Wikipedia Adler-32, 123456789 CRC-32, stored-block roundtrip, real libz.so Fixed-Huffman + LZ77 + RLE decompression & zip-bomb/corruption rejection)"

# Match the failed goal and mutation, or the exact resource and declared limit.
nc1_reason=('asks for `known.s1.result ≡' '% 65520')
nc2_reason=('asks for `known.if-c-eq1.c ≡ crc32_bit' '3988292385')
nc4_reason=('cost bound violated for `codec_cost_tests::adler32` (`cost steps`)' 'declared `cost steps`: 256')
nc7_reason=('cost bound violated for `codec_cost_tests::read_fixed_block` (`cost space`)' 'declared `cost space`: 128')

matches_refusal() {
  local log=$1 rc=$2 text
  shift 2
  [[ $rc == 1 && $# -gt 0 ]] || return 1
  for text; do
    grep -F -- "$text" "$log" >/dev/null || return "$?"
  done
}

# A different failing proof must not satisfy the same check.
reject_other() {
  local other=$1 rc=0
  shift
  matches_refusal "$work/$other.t.log" 1 "$@" || rc=$?
  [[ $rc == 1 ]] || { echo "Unexpected diagnostic match or unreadable log for $other" >&2; exit 1; }
}

run_nc() {
  local label=$1 rt=$2 inv=$3 only=$4
  shift 4
  local rc=0
  "$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
    --crate-name codec_cost_tests --library-crates core \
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
    --crate-name codec_cost_tests --library-crates core \
    --interface "$CORE_DIR/core.rti" \
    --contracts "$CORE_DIR/core.contracts" \
    --contracts "$work/$label.contracts" \
    --antt "Invariants.antt=$inv" \
    --antt "Lib.antt=$work/proofs/Lib.antt" \
    --output "$work/$label.theorem" \
    "$rt" >"$work/$label.t.log" 2>&1 || rc=$?
  if ! matches_refusal "$work/$label.t.log" "$rc" "$@"; then
    echo "ERROR: $label did not fail with expected diagnostic: $*" >&2
    cat "$work/$label.t.log" >&2
    exit 1
  fi
  echo "Negative control PASS: $label (exit=$rc)"
}

echo "=== 4. MFIC Negative Controls (7 functional & resource-bound mutations) ==="
# NC1: Corrupt RFC 1950 Adler-32 modulus 65521 -> 65520
sed 's/s1 = (s1 + (bytes\[i\] as u32)) % 65521;/s1 = (s1 + (bytes[i] as u32)) % 65520;/' \
  "$work/src/main.rt" >"$work/nc1.rt"
run_nc nc1_adler_modulus "$work/nc1.rt" "$work/proofs/Invariants.antt" adler32 "${nc1_reason[@]}"

# NC2: Corrupt RFC 1952 CRC-32 polynomial 0xEDB88320 -> 0xEDB88321
sed 's/0xEDB88320/0xEDB88321/' "$work/src/main.rt" >"$work/nc2.rt"
run_nc nc2_crc32_poly "$work/nc2.rt" "$work/proofs/Invariants.antt" crc32 "${nc2_reason[@]}"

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
run_nc nc4_const_steps_lie "$work/nc4.rt" "$work/proofs/Invariants.antt" adler32 "${nc4_reason[@]}"

# NC5: Lie with `cost mem_bytes { 0 }` on `adler32`
sed 's/cost mem_bytes { length bytes.now }/cost mem_bytes { 0 }/' \
  "$work/src/main.rt" >"$work/nc5.rt"
run_nc nc5_zero_mem_bytes_lie "$work/nc5.rt" "$work/proofs/Invariants.antt" adler32 'cost bound violated for `codec_cost_tests::adler32` (`cost mem_bytes`)'

# NC6: Lie with constant `cost steps { 1000 }` on O(max_out) `read_fixed_block` (zip-bomb ceiling!)
sed 's/cost steps { 18000 \* max_out + 4096 }/cost steps { 1000 }/' \
  "$work/src/main.rt" >"$work/nc6.rt"
run_nc nc6_fixed_const_steps_lie "$work/nc6.rt" "$work/proofs/Invariants.antt" read_fixed_block 'at `max_out` = `1`'

# NC7: Lie with undersized `cost space { 128 }` on `read_fixed_block`
sed 's/cost space { 1216 }/cost space { 128 }/' \
  "$work/src/main.rt" >"$work/nc7.rt"
run_nc nc7_fixed_space_lie "$work/nc7.rt" "$work/proofs/Invariants.antt" read_fixed_block "${nc7_reason[@]}"

reject_other nc2_crc32_poly "${nc1_reason[@]}"
reject_other nc1_adler_modulus "${nc2_reason[@]}"
reject_other nc5_zero_mem_bytes_lie "${nc4_reason[@]}"
reject_other nc6_fixed_const_steps_lie "${nc7_reason[@]}"
echo "Four unrelated refusals rejected"
