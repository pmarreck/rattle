# shellcheck shell=bash
# Sourced by check.sh --cost-controls. Give each change a fresh copy.
: "${here:?source this file from check.sh --cost-controls}"
original=$work
start_case() {
  work="$original/$1"
  mkdir "$work"
  cp -r "$original/src" "$original/specs" "$original/proofs" "$work/"
  d=$work/crate
  mkdir "$d"
  changed "$work/proofs/Lib.antt" "$d/Lib.antt" '/^pub mod Stream$/i pub mod Budget\npub mod Rows'
  rows=$work/proofs/Rows.antt
  encoder=$work/proofs/Budget/Observed/Linked/AnyEncoder.antt
}
prepare() {
  contracts_of "$d" || fail "$d/contracts.log" "the contracts failed before the test"
}
prove() {
  theorem_of "$d" || fail "$d/theorem.log" "the local proof failed before linking"
  "$RATTLE" typing "${LOGIC_ARGS[@]}" --threads 2 --crate-name pb3b \
    --contracts "$CORE_DIR/core.contracts" --output "$d/pb3b.typing" "$d/pb3b.theorem"
}
reject_proof() {
  local name=$1 rc=0
  shift
  theorem_of "$d" "$@" || rc=$?
  refused "$d" "$name" "$rc" 'expected type' 'encode_slice-loop-goal' 'Prim.Native.Nat.ℕ'
  [[ ! -e $d/pb3b.theorem ]] || fail "$d/theorem.log" "a rejected proof produced a theorem"
}

# Even selecting an unrelated function must check the type of the receipt.
wrong_receipt() (
  start_case wrong
  cp "$work/src/main.rt" "$d/main.rt"
  prepare
  changed "$here/proofs/Rows.antt" "$rows" '
    s/^abbrev pub encode_slice-loop-proof : encode_slice-loop-goal$/abbrev pub encode_slice-loop-proof : ℕ/
    s/^encode_slice-loop-proof = .*/encode_slice-loop-proof = 1/'
  reject_proof "a number as the loop proof in a trial" --untracked --trial --only roundtrip_byte
  reject_proof "a number as the loop proof in a full theorem"
)

# The old bill must fail on the additional load. Check the proof error
# and the independent calculation of the traffic, even if both fail.
extra_read() (
  start_case read
  changed "$work/src/main.rt" "$d/main.rt" '/let g = encode_byte(input\[i\]);/i\        let _observed = input[i];'
  prepare
  rc=0
  theorem_of "$d" || rc=$?
  refused "$d" "one extra input read per iteration" "$rc" \
    'expected type `count (work sys) ≡ some 4`' \
    '(some 5) (some 4)' \
    'cost bound violated for `pb3b::encode_slice` (`cost mem_bytes`)' \
    'computed MIR mem_bytes: (length(input.now) * 5)'
)

# Add a second requirement on the same helper ID with a changed body.
# The local proof only uses the original requirement. The link must
# check both, even though the first of them is unnecessary to the proof.
changed_helper() (
  start_case helper
  cp "$work/src/main.rt" "$d/main.rt"
  prepare
  cat >"$work/extra" <<'ANTT'
from RattleLanguage.Syntax use Function, seq, block, skip
from std.Option use Option
from std.List use List
from std.Path use ap

abbrev later : List (Option Function) → List (Option Function)
later [] = []
later (_ ∷ xs) = xs
ANTT
  sed -i -e "/^from std.Path use refl, subst$/r $work/extra" \
    -e 's/helpers = needs;/helpers = (g.id, record f { body = seq (block skip) f.body }) ∷ needs;/' \
    -e 's/proof = charged/proof = λ p j h ok. charged p j h (ap later ok)/' "$encoder"
  grep -qF 'ap later ok' "$encoder"
  prove
  rc=0
  "$RATTLE" verdict "${LOGIC_ARGS[@]}" --threads 2 --crate-name pb3b --mir --cost-report \
    --output "$d/pb3b.verdict" "$CORE_DIR/core.theorem" "$d/pb3b.theorem" \
    >"$d/costs" 2>"$d/verdict.log" || rc=$?
  [[ $rc == 1 && ! -s $d/costs ]] || fail "$d/verdict.log" "expected a failed link without a report"
  for text in 'Links Measured.running' 'The cost proof for `pb3b::encode_slice`' 'core::slice::impl-RefSlice'; do
    grep -qF "$text" "$d/verdict.log" || fail "$d/verdict.log" "missing link diagnostic for $text"
  done
  echo "Refused at link: the helper with a changed body"
)

# Keep both functions private in a library, then link a separate caller.
private_functions() (
  start_case private
  changed "$work/src/main.rt" "$d/main.rt" '
    s/^pub fn encode_slice(/fn encode_slice(/
    s/^pub fn decode_slice(/fn decode_slice(/
    s/^fn main()/pub fn run_checks()/'
  grep -q '^fn encode_slice(' "$d/main.rt"
  grep -q '^fn decode_slice(' "$d/main.rt"
  # The three loops in the renamed entry point still need their invariants and measures.
  changed "$work/proofs/Invariants.antt" "$d/Invariants.antt" 's/\<main\>/run_checks/g'
  changed "$here/proofs/Rows.antt" "$rows" 's/^from Rattle\.pb3b\.contracts use/from Rattle.pb3b.crate.contracts use/'
  prepare
  prove
  "$RATTLE" interface --library-crates core --crate-name pb3b --threads 2 \
    --interface "$CORE_DIR/core.rti" --output "$d/pb3b.rti" "$d/main.rt"
  cat >"$d/upper.rt" <<'RT'
#![targets("x86_64-linux")]
#![total]
fn main() -> u8 { pb3b::run_checks() }
RT
  top=("${LOGIC_ARGS[@]}" --library-crates core --threads 2 --crate-name upper)
  deps=(--interface "$CORE_DIR/core.rti" --interface "$d/pb3b.rti"
        --contracts "$CORE_DIR/core.contracts" --contracts "$d/pb3b.contracts")
  "$RATTLE" contracts "${top[@]}" "${deps[@]}" --output "$d/upper.contracts" "$d/upper.rt"
  "$RATTLE" theorem "${top[@]}" "${deps[@]}" --contracts "$d/upper.contracts" --output "$d/upper.theorem" "$d/upper.rt"
  "$RATTLE" typing "${top[@]}" --contracts "$CORE_DIR/core.contracts" --contracts "$d/pb3b.contracts" \
    --output "$d/upper.typing" "$d/upper.theorem"
  "$RATTLE" verdict "${top[@]}" --mir --cost-report --output "$d/upper.verdict" \
    "$CORE_DIR/core.theorem" "$d/pb3b.theorem" "$d/upper.theorem" >"$d/costs"
  check_slice_report "$d/costs"
  echo "Passed: both private slice functions have linked cost proofs"
)

run_cost_pair wrong_receipt extra_read
run_cost_pair changed_helper private_functions
