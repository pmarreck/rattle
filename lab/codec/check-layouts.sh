# shellcheck shell=bash
# Use the same inputs as the untracked theorem tests, this time with
# a main so we can link the program and check the evidence for every row.
# shellcheck source=rattle/tests/prover/bounded-layouts.sh
source "$root/rattle/tests/prover/bounded-layouts.sh"

layout_report() (
  local name=$1 depth=$2 dir=$work/$1-$2 crate
  mkdir "$dir"
  layout_inputs "$dir"
  echo 'fn main() -> u8 cost steps { 2 } { 0 }' >>"$dir/$name.rt"
  cat >"$dir/Lib.antt" <<'ANTT'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
pub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic
ANTT
  local common=(--threads 2 --library-crates core)
  local logic=("${LOGIC_ARGS[@]}" --max-type-depth "$depth")
  local interfaces=(--interface "$RATTLE_CORE_DIR/core.rti")
  local contracts=(--contracts "$RATTLE_CORE_DIR/core.contracts")
  local theorems=("$RATTLE_CORE_DIR/core.theorem")
  local deps=()
  if [[ $name == addresses ]]; then deps=(base other); fi
  for crate in "${deps[@]}" "$name"; do
    local flags=("${common[@]}" --crate-name "$crate")
    local args=("${flags[@]}" "${logic[@]}" "${interfaces[@]}" "${contracts[@]}")
    local output=$dir/$crate
    "$RATTLE" contracts "${args[@]}" --output "$output.contracts" "$output.rt"
    "$RATTLE" theorem "${args[@]}" --contracts "$output.contracts" --antt "Lib.antt=$dir/Lib.antt" \
      --output "$output.theorem" "$output.rt"
    local typing=("$RATTLE" typing "${flags[@]}" "${logic[@]}" "${contracts[@]}" --output "$output.typing" "$output.theorem")
    # The local cost proof can finish even if the linked MIR's types
    # are too deep. This refusal must come from the ordinary type check.
    if [[ $name == deep && $depth == 16 ]]; then
      local rc=0
      "${typing[@]}" 2>"$dir/typing.log" || rc=$?
      if [[ $rc != 1 || -e $output.typing ]] ||
         ! grep -Fq 'the MIR of `deep` fails its type check with `--max-type-depth 16`' "$dir/typing.log"; then
        cat "$dir/typing.log" >&2
        exit 1
      fi
      echo "Refused: the deep type exceeds the MIR type-depth limit of 16"
      exit 0
    fi
    "${typing[@]}"
    if [[ $crate != "$name" ]]; then
      "$RATTLE" interface "${flags[@]}" "${interfaces[@]}" --output "$output.rti" "$output.rt"
      interfaces+=(--interface "$output.rti")
      contracts+=(--contracts "$output.contracts")
    fi
    theorems+=("$output.theorem")
  done
  "$RATTLE" verdict "${common[@]}" --crate-name "$name" "${logic[@]}" --mir --cost-report \
    --output "$dir/result" "${theorems[@]}" >"$dir/report"
  awk -F '\t' '$1 ~ /^[0-9]+$/ {
    if (NF != 12 || $11 != "x86_64-linux") exit 1
    print $2, $6, $7, $8, $9, $12
  }' "$dir/report" | LC_ALL=C sort >"$dir/rows"
  if [[ $name == deep ]]; then
    diff -u - "$dir/rows" <<'ROWS'
core::slice::impl-RefSlice-a-T-3::len not-examined not-examined - not-examined -
deep::main 2 proved no-access no-limit 0
deep::nth 8 proved joint proved 0
deep::width 20 proved joint proved 0
ROWS
  else
    diff -u - "$dir/rows" <<'ROWS'
addresses::foreign 8 proved joint proved 0
addresses::generic 8 proved joint proved 0
addresses::local 8 proved joint proved 0
addresses::main 2 proved no-access no-limit 0
addresses::optional 8 proved joint proved 0
addresses::variant 8 proved joint proved 0
ROWS
  fi
  echo "Matched linked costs for $name at depth $depth"
)
layout_report deep 16
layout_report deep 48
layout_report deep 128
layout_report addresses 128
