#!/usr/bin/env bash
# Proves the Rattle PrintableBinary crate (`pb3b`), runs it, and tries changes that have to fail.
# Use --cost-report with a tracked core build to print just the linked cost report.
# Use --cost-controls with the same build to test the proof and link checks separately.
#
#   1. `rattle contracts` and `rattle theorem` on src, specs and proofs, with the 256 entries of the
#      published ../character_map.txt compared with the specification.
#   2. The program's own check, in a build without proofs.
#   3. 21 controls: a wrong entry in the specification or in the published map, a second spelling, a recursion whose stack
#      grows, seven false cost limits, and ten programs that do the wrong thing. Where such a program
#      needs a new branch, the changed function of a twin with the right value has to pass a trial proof.
set -euo pipefail
set +f

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
# shellcheck source=lab/codec/printable_binary/logic.sh
source "$here/logic.sh"

if [[ ${1:-} == --cost-report && -n ${2:-} ]]; then
  work=$2
  mkdir -- "$work"
else
  work=$(mktemp -d)
  trap 'rm -rf -- "${work:?}"' EXIT
fi
cp -r "$here/src" "$here/specs" "$here/proofs" "$work/"
# The proof follows the decoder's branch order. Recreate its cases from
# the map and compare with what every consumer of the proof compiles.
luajit "$here/published_map.lua" "$here/../character_map.txt" rows >"$work/rows"
sed -n '/^-- Begin rows from published_map.lua$/,/^-- End rows from published_map.lua$/{ /^--/!p; }' \
  "$work/proofs/Canonical.antt" >"$work/included"
if ! cmp "$work/rows" "$work/included"; then
  echo "The canonical proof rows differ from the published map. Check the branch order and splits in specs/Lib.antt." >&2
  exit 1
fi
cp "$work/proofs/Lib.antt" "$work/plain.antt"
luajit "$here/published_map.lua" "$here/../character_map.txt" >>"$work/proofs/Lib.antt"

fail() {
  local log=$1 message=$2
  cat "$log" >&2
  echo "ERROR: $message" >&2
  exit 1
}
threads=8
tracking=(--untracked)
report=()
if [[ ${1:-} == --cost-report || ${1:-} == --cost-controls ]]; then
  threads=2
  tracking=()
  report=(--cost-report)
fi
crate=("${tracking[@]}" --threads "$threads" --crate-name pb3b --library-crates core
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts")

# contracts_of DIR: DIR has main.rt, and may have its own Spec.antt.
contracts_of() {
  local d=$1 spec=$work/specs/Lib.antt
  if [[ -f $d/Spec.antt ]]; then spec=$d/Spec.antt; fi
  "$RATTLE" contracts "${LOGIC_ARGS[@]}" "${crate[@]}" --antt "Lib.antt=$spec" \
    --output "$d/pb3b.contracts" "$d/main.rt" >"$d/contracts.log" 2>&1
}
# theorem_of DIR [OPTION]...: DIR may have its own Invariants.antt or Lib.antt.
theorem_of() {
  local d=$1 invariants=$work/proofs/Invariants.antt lib=$work/plain.antt
  shift
  if [[ -f $d/Invariants.antt ]]; then invariants=$d/Invariants.antt; fi
  if [[ -f $d/Lib.antt ]]; then lib=$d/Lib.antt; fi
  # Only the real program asks for a proof about the whole link. Trials
  # change the MIR and check individual functional or cost obligations.
  local extra=() file
  if [[ $d == "$work/crate" ]]; then
    extra+=(--antt "Rows.antt=$work/proofs/Rows.antt" --antt "Budget.antt=$work/proofs/Budget.antt")
    while IFS= read -r file; do
      extra+=(--antt "${file#"$work/proofs/"}=$file")
    done < <(find "$work/proofs/Budget" -name '*.antt' | LC_ALL=C sort)
  fi
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" "${crate[@]}" "$@" --contracts "$d/pb3b.contracts" \
    --antt "Invariants.antt=$invariants" --antt "Lib.antt=$lib" \
    "${extra[@]}" --antt "Canonical.antt=$work/proofs/Canonical.antt" \
    --antt "Stream.antt=$work/proofs/Stream.antt" --output "$d/pb3b.theorem" "$d/main.rt" >"$d/theorem.log" 2>&1
}
# changed FROM TO SED: a copy with a change, which has to change something.
changed() {
  sed "$3" "$1" >"$2"
  if cmp -s "$1" "$2"; then echo "ERROR: missing change: $3" >&2; exit 1; fi
}
# refused DIR LABEL STATUS TEXT...: it was refused, and the log has each TEXT.
refused() {
  local d=$1 label=$2 rc=$3 text
  shift 3
  if [[ $rc != 1 ]]; then fail "$d/theorem.log" "$label was not refused (exit $rc)"; fi
  for text; do
    grep -qF -- "$text" "$d/theorem.log" || fail "$d/theorem.log" "$label was refused for another reason: no '$text'"
  done
  echo "Refused: $label"
}

check_slice_report() {
  awk -F '\t' '
    NR == 1 && $0 != "# rattle-cost-v3 x86_64-linux" { exit 1 }
    $1 ~ /^[0-9]+$/ { rows++ }
    $2 == "pb3b::encode_slice" || $2 == "pb3b::decode_slice" {
      if (seen[$2]++ || NF != 12 || $6 != "loop" || $7 != "proved" ||
          $8 != "load-store" || $9 != "proved" || $10 != "checked") exit 1
    }
    $2 == "pb3b::decode_glyph_slice" || $2 == "pb3b::decode_glyph" {
      if (seen[$2]++ || NF != 12 || $6 != ($2 == "pb3b::decode_glyph_slice" ? 176 : 280) ||
          $7 != "proved" || $8 != "joint" || $9 != "proved" || $10 != "checked" || $12 != 3) exit 1
    }
    END { if (length(seen) != 4 || $0 != "# end " rows) exit 1 }
  ' "$1" || fail "$1" "missing evidence for a slice or glyph function"
}
the_crate() {
  local d=$work/crate
  mkdir "$d"; cp "$work/src/main.rt" "$d/"
  changed "$work/proofs/Lib.antt" "$d/Lib.antt" '/^pub mod Stream$/i pub mod Budget\npub mod Rows'
  contracts_of "$d" || fail "$d/contracts.log" "the crate's contracts failed"
  theorem_of "$d" || {
    if grep -q "Canonical.antt:" "$d/theorem.log"; then
      echo "Check whether the decoder branch order or splits changed in specs/Lib.antt." >&2
    fi
    fail "$d/theorem.log" "the crate's theorem failed"
  }
  "$RATTLE" typing "${LOGIC_ARGS[@]}" --threads 2 --crate-name pb3b \
    "${tracking[@]}" --contracts "$CORE_DIR/core.contracts" --output "$d/pb3b.typing" \
    "$d/pb3b.theorem" >"$d/typing.log" 2>&1 || fail "$d/typing.log" "the crate's typing proof failed"
  "$RATTLE" verdict "${LOGIC_ARGS[@]}" --threads 2 --crate-name pb3b --mir \
    "${tracking[@]}" "${report[@]}" --output "$d/pb3b.verdict" \
    "$CORE_DIR/core.theorem" "$d/pb3b.theorem" >"$d/costs" 2>"$d/verdict.log" ||
    fail "$d/verdict.log" "the linked MIR verdict failed"
  if (( ${#report[@]} )); then
    check_slice_report "$d/costs"
    cat "$d/costs"
    return
  fi
  echo "Proved: pb3b, with all 256 entries of the published map"
}
native() {
  "$RATTLE" build --unproved --threads 8 --crate-name pb3b --library-crates core --output "$work/pb3b" \
    "core=$CORE_DIR/core.rti" "pb3b=$work/src/main.rt,core" >"$work/build.log" 2>&1 || fail "$work/build.log" "the build failed"
  timeout 60 "$work/pb3b" || fail "$work/build.log" "the native check failed"
  echo "Passed: the native check, in a build without proofs"
}
wrong_specification() {
  local d=$work/specification rc=0
  mkdir "$d"; cp "$work/src/main.rt" "$d/"
  changed "$work/specs/Lib.antt" "$d/Spec.antt" 's/(194, 183, 0, 2)/(194, 184, 0, 2)/'
  contracts_of "$d" || fail "$d/contracts.log" "the wrong specification failed before its proof"
  theorem_of "$d" --trial || rc=$?
  refused "$d" "a wrong entry in the specification" "$rc" \
    enc_hi_0-returns-clause-spec all_rt_256_holds all_prefix_256_holds
}
wrong_map() {
  local d=$work/map rc=0
  mkdir "$d"; cp "$work/src/main.rt" "$d/"; cp "$work/plain.antt" "$d/Lib.antt"
  luajit "$here/published_map.lua" "$here/../character_map.txt" swap >>"$d/Lib.antt"
  contracts_of "$d" || fail "$d/contracts.log" "the contracts failed"
  theorem_of "$d" --trial --only encode_byte || rc=$?
  refused "$d" "a published map with its first two entries swapped" "$rc" published_byte_000 published_byte_001
}
growing_stack() {
  local d=$work/stack rc=0
  mkdir "$d"; cp "$work/src/main.rt" "$d/"
  cat >>"$d/main.rt" <<'EOF'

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
  changed "$work/proofs/Invariants.antt" "$d/Invariants.antt" \
    's/use decode_slice-given, encode_slice-given,/use decode_slice-given, encode_rec_bad-size-type, encode_slice-given,/'
  printf '\nabbrev pub encode_rec_bad-size {𝓁} : encode_rec_bad-size-type {𝓁}\nencode_rec_bad-size rem b = rem\n' >>"$d/Invariants.antt"
  contracts_of "$d" || fail "$d/contracts.log" "the recursion failed before its proof"
  theorem_of "$d" --trial --only encode_rec_bad || rc=$?
  refused "$d" "a stack that grows under a constant limit" "$rc" 'Prim.Native.Nat.◌≤◌ 600 512' 'at `rem` = `1`'
}
# false_limit NAME FUNCTION SED TEXT...
false_limit() {
  local d=$work/limit_$1 function=$2 rc=0 label="a false limit: $1"
  mkdir "$d"
  changed "$work/src/main.rt" "$d/main.rt" "$3"
  shift 3
  contracts_of "$d" || fail "$d/contracts.log" "$label failed before its proof"
  theorem_of "$d" --trial --only "$function" || rc=$?
  refused "$d" "$label" "$rc" "$@"
}

# The next programs do the wrong thing. They get higher cost limits, and so does each twin, so that only
# the wrong result is left to refuse.
looser='s/cost steps { 300 \*/cost steps { 600 */; s/cost steps { 1110 \*/cost steps { 2220 */
s/cost space { 512 }/cost space { 2048 }/; s/cost space { 784 }/cost space { 4096 }/'
# twin NAME FUNCTION SED
twin() {
  local d=$work/twin_$1 function=$2
  mkdir "$d"
  changed "$work/src/main.rt" "$d/loose.rt" "$looser"
  changed "$d/loose.rt" "$d/main.rt" "$3"
  contracts_of "$d" || fail "$d/contracts.log" "the twin of $1 failed before its proof"
  theorem_of "$d" --trial --only "$function" || fail "$d/theorem.log" "the twin of $1 has the right result and was refused"
  echo "Passed a trial proof: the twin of $1"
}
# A name in the context or in a suggested proof doesn't count. Require the
# comparison or goal in the very error that we expect, even among others.
result_error() {
  awk -v headline="$2" -v detail="${3-}" '
    /^error: / {
      here = index($0, headline) != 0
      if (here && !length(detail)) found = 1
      next
    }
    here && index($0, detail) == 1 { found = 1 }
    END { exit !found }
  ' "$1"
}
# wrong NAME FUNCTION SED HEADLINE [DETAIL]
wrong() {
  local name=$1 function=$2 d=$work/wrong_$1 rc=0
  mkdir "$d"
  changed "$work/src/main.rt" "$d/loose.rt" "$looser"
  changed "$d/loose.rt" "$d/main.rt" "$3"
  shift 3
  contracts_of "$d" || fail "$d/contracts.log" "$name failed before its proof"
  theorem_of "$d" --trial --only "$function" || rc=$?
  if grep -Eq 'cost bound violated|has no field|there is no|not in scope' "$d/theorem.log"; then
    fail "$d/theorem.log" "$name has another fault than its result"
  fi
  if [[ $rc != 1 ]]; then fail "$d/theorem.log" "$name was not refused (exit $rc)"; fi
  result_error "$d/theorem.log" "$@" || fail "$d/theorem.log" "$name needs its own error"
  echo "Refused: the program $name"
}
limit() {
  case $1 in
    glyph_steps) false_limit "$1" decode_glyph 's/cost steps { 1384 }/cost steps { 1383 }/' \
      'cost bound violated for `pb3b::decode_glyph` (`cost steps`)' 'computed MIR steps: 1384' ;;
    glyph_bytes) false_limit "$1" decode_glyph '/pub fn decode_glyph(/,/cost space/ s/cost mem_bytes { 3 }/cost mem_bytes { 2 }/' \
      'cost bound violated for `pb3b::decode_glyph` (`cost mem_bytes`)' 'computed MIR mem_bytes: 3' ;;
    glyph_space) false_limit "$1" decode_glyph 's/cost space { 936 }/cost space { 935 }/' \
      'cost bound violated for `pb3b::decode_glyph` (`cost space`)' 'computed MIR space: 936' ;;
    encode_steps) false_limit "$1" encode_slice 's/cost steps { 300 \* (length input.now) + 28 }/cost steps { 1024 }/' \
      1024 'at `native.List.length input.now` = `4`' ;;
    encode_bytes) false_limit "$1" encode_slice '/pub fn encode_slice/,/cost space/ s/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' \
      'cost bound violated for `pb3b::encode_slice` (`cost mem_bytes`)' ;;
    decode_steps) false_limit "$1" decode_slice 's/cost steps { 1110 \* (length input.now) + 75 }/cost steps { 1024 }/' \
      'Prim.Native.Nat.◌≤◌ (Prim.Native.Nat.◌+◌ (Prim.Native.Nat.◌+◌ 22 (Prim.Native.Nat.◌+◌ (Prim.Native.Nat.◌*◌ (native.List.length input.now) 1087) 3)) 48) 1024' 'at `native.List.length input.now` = `1`' ;;
    decode_bytes) false_limit "$1" decode_slice '/pub fn decode_slice/,/cost space/ s/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' \
      'cost bound violated for `pb3b::decode_slice` (`cost mem_bytes`)' ;;
  esac
}
# pair NAME twin|wrong: VALUE is the only difference between the two.
pair() {
  local change right wrong_value function headline detail=
  case $1 in
    late_offset) # in bounds, one byte into the bad glyph
      function=decode_slice right=pos wrong_value='pos + 1'
      headline='where one has `known.if-rem-ge2-then-not-valid.value` (expected), right after `decode_one (drop`, and the other has `known.loop-step.pos` (found)'
      change='s/err_pos: pos }/err_pos: if rem >= 2 { VALUE } else { pos } }/' ;;
    before_ff) # a good byte immediately before an invalid final FF
      function=decode_slice right=d.byte wrong_value=0
      headline='where one has `way.after-if-rem-eq2.value` (expected)'
      detail='      and the other has `way.decode_glyph_raw-d.result.byte` (found)'
      change='s/out\[written\] = d\.byte;/out[written] = if rem == 2 \&\& b1 == 255 { VALUE } else { d.byte };/' ;;
    single_byte) # a single byte is decoded as 0
      function=decode_slice right=d.byte wrong_value=0
      headline='where one has `way.if-n-eq1.value` (expected)'
      detail='      and the other has `way.decode_glyph_raw-d.result.byte` (found)'
      change='s/out\[written\] = d\.byte;/out[written] = if n == 1 { VALUE } else { d.byte };/' ;;
    third_of_four) # the third of four decoded bytes is 0
      function=decode_slice right=d.byte wrong_value=0
      headline='where one has `way.after-if-n-eq4.value` (expected)'
      detail='      and the other has `way.decode_glyph_raw-d.result.byte` (found)'
      change='s/out\[written\] = d\.byte;/out[written] = if n == 4 \&\& written == 2 { VALUE } else { d.byte };/' ;;
    long_input) # the first encoded byte of a long input is 0
      function=encode_slice right=g.b0 wrong_value=0
      headline='where one has `known.encode_byte-g.result.b0` (expected) and the other has `known.after-if-n-gt1000.value` (found)'
      change='s/out\[pos\] = g\.b0;/out[pos] = if n > 1000 \&\& i == 0 { VALUE } else { g.b0 };/' ;;
    refuses_good) # of seven bytes, it looks at two where it needs three, and so refuses good input
      function=decode_slice right=3 wrong_value=2
      headline='expected type `known.if-rem-ge3-then-pos-n.avail ≡ 3`, but this has type `Equal {𝓁} ℕ known.if-rem-ge3-then-pos-n.avail way.if-n-eq7.avail`'
      change='s/if rem >= 3 { 3 } else { rem as u8 }/if rem >= 3 { if n == 7 { VALUE } else { 3 } } else { rem as u8 }/' ;;
  esac
  case $2 in
    twin) twin "$1" "$function" "${change/VALUE/"$right"}" ;;
    wrong) wrong "$1" "$function" "${change/VALUE/"$wrong_value"}" "$headline" "$detail" ;;
  esac
}
misplaced_byte() { # the second byte of a glyph lands one place too far
  wrong misplaced_byte encode_slice 's/out\[pos + 1\] = g\.b1;/out[pos + 2] = g.b1;/' \
    'where one has `1` (expected) and the other has `2` (found)'
}
alternate_spelling() {
  local d=$work/alternate rc=0
  mkdir "$d"
  # Both the code and its specification accept C2 80 as an extra spelling of A.
  changed "$work/src/main.rt" "$d/main.rt" '/^fn dec2_194_lo(/,/^}/ {
    /match b1 {/a\        0x80 => Decoded { valid: true, byte: 0x41, consumed: 2 },
  }'
  changed "$work/specs/Lib.antt" "$d/Spec.antt" '/^dec2_194_lo b1 =$/ {
    n
    s/(false, 0, 0)/cond (eqb b1 128) (true, 65, 2) (false, 0, 0)/
  }'
  cp "$work/proofs/Lib.antt" "$d/Lib.antt"
  cat >>"$d/Lib.antt" <<'ANTT'

pub alias_input : decode_list (194 ∷ 128 ∷ []) ≡ Some (65 ∷ [])
alias_input = refl
pub primary_input : decode_list (65 ∷ []) ≡ Some (65 ∷ [])
primary_input = refl
pub still_writes_A : encode_list (65 ∷ []) ≡ 65 ∷ []
still_writes_A = refl
ANTT
  contracts_of "$d" || fail "$d/contracts.log" "the second spelling failed before its proof"
  theorem_of "$d" || rc=$?
  if [[ $rc != 1 ]] || ! result_error "$d/theorem.log" 'expected type `Right (194 ∷ b ∷ []) 2 (dec2_194 b)`'; then
    fail "$d/theorem.log" "expected the canonical proof for lead byte 194 to reject a second spelling of A"
  fi
  echo "Refused: a second spelling of A"
}

accepts_bad() { # calls malformed input good
  wrong accepts_bad decode_slice 's/ok: false, len: written, err_pos: pos/ok: true, len: written, err_pos: pos/' \
    '`decode_slice` has goals that its tactic' '    goal returns-then-not-valid-clause-decodes, line '
}

wrong_offset() { # reports the output byte count as the input offset
  wrong wrong_offset decode_slice 's/err_pos: pos }/err_pos: written }/' \
    'where one has `known.loop-step.written` (expected), right after `decode_one (drop`, and the other has `known.loop-step.pos` (found)'
}
wrong_count() { # reports the input offset as the output byte count
  wrong wrong_count decode_slice 's/len: written, err_pos: pos/len: pos, err_pos: pos/' \
    'where one has `known.loop-step.pos` (expected), right after `Some (take known.loop-step.written known.loop-step.out) ≡ Some (take`' \
    '      and the other has `known.loop-step.written` (found)'
}

if [[ ${1:-} == --cost-controls ]]; then
  # shellcheck source=lab/codec/printable_binary/cost-controls.sh
  source "$here/cost-controls.sh"
  exit 0
fi

if (( ${#report[@]} )); then
  the_crate
  exit 0
fi

# The jobs don't depend on each other. Four run at a time, and all have to pass.
jobs=(the_crate native wrong_specification wrong_map growing_stack
  "limit glyph_steps" "limit glyph_bytes" "limit glyph_space"
  "limit encode_steps" "limit encode_bytes" "limit decode_steps" "limit decode_bytes"
  "pair single_byte twin" "pair single_byte wrong" "pair third_of_four twin" "pair third_of_four wrong"
  "pair long_input twin" "pair long_input wrong" "pair refuses_good twin" "pair refuses_good wrong"
  misplaced_byte accepts_bad alternate_spelling wrong_offset wrong_count
  "pair late_offset twin" "pair late_offset wrong" "pair before_ff twin" "pair before_ff wrong")
running=0 status=0
for i in "${!jobs[@]}"; do
  if ((running == 4)); then
    wait -n || status=1
    running=$((running - 1))
  fi
  # shellcheck disable=SC2086 # a job is a function with its arguments
  (${jobs[i]}) >"$work/job_$i" 2>&1 &
  running=$((running + 1))
done
while ((running > 0)); do
  wait -n || status=1
  running=$((running - 1))
done
for i in "${!jobs[@]}"; do cat "$work/job_$i"; done
if ((status != 0)); then
  echo "ERROR: a check failed" >&2
  exit 1
fi
echo "pb3b is proved, 6 twins passed a trial proof, and all 21 controls were refused"
