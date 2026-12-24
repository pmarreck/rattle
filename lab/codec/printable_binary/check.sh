#!/usr/bin/env bash
# Proves the Rattle PrintableBinary crate (`pb3b`), runs it, and tries changes that have to fail.
#
#   1. `rattle contracts` and `rattle theorem` on src, specs and proofs, with the 256 entries of the
#      published ../character_map.txt compared with the specification.
#   2. The program's own check, in a build without proofs.
#   3. 13 controls: a wrong entry in the specification or in the published map, a recursion whose stack
#      grows, four false cost limits, and six programs that do the wrong thing. Where such a program
#      needs a new branch, the changed function of a twin with the right value has to pass a trial proof.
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
cp "$work/proofs/Lib.antt" "$work/plain.antt"
luajit "$here/published_map.lua" "$here/../character_map.txt" >>"$work/proofs/Lib.antt"

fail() {
  local log=$1 message=$2
  cat "$log" >&2
  echo "ERROR: $message" >&2
  exit 1
}
crate=(--untracked --threads 8 --crate-name pb3b --library-crates core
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
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" "${crate[@]}" "$@" --contracts "$d/pb3b.contracts" \
    --antt "Invariants.antt=$invariants" --antt "Lib.antt=$lib" \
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

the_crate() {
  local d=$work/crate
  mkdir "$d"; cp "$work/src/main.rt" "$d/"; cp "$work/proofs/Lib.antt" "$d/"
  contracts_of "$d" || fail "$d/contracts.log" "the crate's contracts failed"
  theorem_of "$d" || fail "$d/theorem.log" "the crate's theorem failed"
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
# wrong NAME FUNCTION SED TEXT...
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
  refused "$d" "the program $name" "$rc" "$@"
}
limit() {
  case $1 in
    encode_steps) false_limit "$1" encode_slice 's/cost steps { 300 \* (length input.now) + 28 }/cost steps { 1024 }/' \
      1024 'at `native.List.length input.now` = `4`' ;;
    encode_bytes) false_limit "$1" encode_slice '/pub fn encode_slice/,/cost space/ s/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' \
      'cost bound violated for `pb3b::encode_slice` (`cost mem_bytes`)' ;;
    decode_steps) false_limit "$1" decode_slice 's/cost steps { 1110 \* (length input.now) + 75 }/cost steps { 1024 }/' \
      1024 1110 'at `native.List.length input.now` = `1`' ;;
    decode_bytes) false_limit "$1" decode_slice '/pub fn decode_slice/,/cost space/ s/cost mem_bytes { 4 \* (length input.now) }/cost mem_bytes { 0 }/' \
      'cost bound violated for `pb3b::decode_slice` (`cost mem_bytes`)' ;;
  esac
}
# pair NAME twin|wrong: VALUE is the only difference between the two.
pair() {
  local change right wrong_value function text
  case $1 in
    single_byte) # a single byte is decoded as 0
      function=decode_slice text='way.if-n-eq1.value' right=d.byte wrong_value=0
      change='s/out\[written\] = d\.byte;/out[written] = if n == 1 { VALUE } else { d.byte };/' ;;
    third_of_four) # the third of four decoded bytes is 0
      function=decode_slice text='way.after-if-n-eq4.value' right=d.byte wrong_value=0
      change='s/out\[written\] = d\.byte;/out[written] = if n == 4 \&\& written == 2 { VALUE } else { d.byte };/' ;;
    long_input) # the first encoded byte of a long input is 0
      function=encode_slice text='known.after-if-n-gt1000.value' right=g.b0 wrong_value=0
      change='s/out\[pos\] = g\.b0;/out[pos] = if n > 1000 \&\& i == 0 { VALUE } else { g.b0 };/' ;;
    refuses_good) # of seven bytes, it looks at two where it needs three, and so refuses good input
      function=decode_slice text='avail ≡ 3' right=3 wrong_value=2
      change='s/if rem >= 3 { 3 } else { rem as u8 }/if rem >= 3 { if n == 7 { VALUE } else { 3 } } else { rem as u8 }/' ;;
  esac
  case $2 in
    twin) twin "$1" "$function" "${change/VALUE/"$right"}" ;;
    wrong) wrong "$1" "$function" "${change/VALUE/"$wrong_value"}" "$text" ;;
  esac
}
misplaced_byte() { # the second byte of a glyph lands one place too far
  wrong misplaced_byte encode_slice 's/out\[pos + 1\] = g\.b1;/out[pos + 2] = g.b1;/' \
    'where one has `1` (expected) and the other has `2` (found)'
}
accepts_bad() { # calls malformed input good
  wrong accepts_bad decode_slice 's/ok: false, len: written, err_pos: pos/ok: true, len: written, err_pos: pos/' \
    returns-then-not-valid-clause-decodes
}

# The jobs don't depend on each other. Four run at a time, and all have to pass.
jobs=(the_crate native wrong_specification wrong_map growing_stack
  "limit encode_steps" "limit encode_bytes" "limit decode_steps" "limit decode_bytes"
  "pair single_byte twin" "pair single_byte wrong" "pair third_of_four twin" "pair third_of_four wrong"
  "pair long_input twin" "pair long_input wrong" "pair refuses_good twin" "pair refuses_good wrong"
  misplaced_byte accepts_bad)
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
echo "pb3b is proved, 4 twins passed a trial proof, and all 13 controls were refused"
