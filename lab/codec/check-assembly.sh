# shellcheck shell=bash
# An assembly proof establishes behavior. A step proof for its fallback
# body would not establish a cost for the selected machine code.
assembly_costs() (
  set -euo pipefail
  local dir=$work/assembly processor status
  mkdir "$dir"
  cd "$dir"
  local args=(--threads 2 --crate-name app --library-crates app "${LOGIC_ARGS[@]}")
  local wide=x86-64-v4+vbmi2+vnni+vpopcntdq
  cat >main.rt <<'RT'
#![bounded]
#[unbounded]
#[total]
asm fn idle(_x: u64)
    for "x86-64-v4+vbmi2+vnni+vpopcntdq" { specs.body }
{}
fn main() -> u8
    cost steps { 2 }
    cost mem_bytes { 0 }
    cost space { 128 }
{ 0 }
RT
  # Use the two-instruction proof from tests/prover/assembly.sh.
  # The unreachable third instruction requires the wider processor.
  cat >specs.antt <<'ANTT'
from RattleAssembly.WideNotation use vpdpbusd
from RattleAssembly.Notation use vreg
from std.List use [], ◌∷◌
from RattleAssembly.Body use Body
from RattleAssembly.Notation use mov, rax, rdi, reg, ret
abbrev pub body : Body
body = record { code = [ mov rax (reg rdi), ret, vpdpbusd 0 1 (vreg 2) ]; Claims = Unit }
ANTT
  cat >proof.antt <<'ANTT'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
use Rattle.app.crate.assembly as assembly
from RattleAssembly.Machine use performs, returns
from std.Path use refl

pub idle-asm-by_hand {𝓁} : assembly.idle {𝓁}
idle-asm-by_hand _ _ _ _ = record {
  result = tt;
  left = tt;
  is_valid = (tt, tt);
  is_allowed = tt;
  is_only = λ _ _ _ _. (refl, refl);
  computes = record {
    floats_fit = omega;
    runs = λ _ _. performs _ _ (refl, refl) (returns (refl, tt, tt));
  };
}
ANTT

  refused_cost() {
    local expected=$1 out=$2.out errors=$2.errors
    shift
    status=0
    "$RATTLE" "$@" >"$out" 2>"$errors" || status=$?
    if [[ $status != 1 || -s $out ]] || ! grep -Fq "$expected" "$errors" ||
        ! grep -Fxq 'found 1 error' "$errors" || grep -Fq 'compiler bug' "$errors"; then
      cat "$errors" >&2
      echo "Expected refusal for $expected" >&2
      exit 1
    fi
  }

  # An asm function cannot claim a cost directly or supply a price to a caller.
  sed -e '/^#\[unbounded\]$/d' -e '/^asm fn/a\    cost steps { 32 }' main.rt >direct.rt
  refused_cost 'contract can have only plain' contracts "${args[@]}" --output direct.contracts \
    --antt Lib.antt=specs.antt direct.rt
  sed -e 's/steps { 2 }/steps { 128 }/' -e 's/^{ 0 }$/{ idle(0); 0 }/' main.rt >caller.rt
  "$RATTLE" contracts "${args[@]}" --output caller.contracts --antt Lib.antt=specs.antt caller.rt
  refused_cost 'bounded function `app::main` calls unbounded function `app::idle`' \
    theorem "${args[@]}" --processor "$wide" --output caller.theorem --contracts caller.contracts \
    --antt Lib.antt=proof.antt caller.rt

  "$RATTLE" contracts "${args[@]}" --output app.contracts --antt Lib.antt=specs.antt main.rt
  for processor in x86-64-v3 "$wide"; do
    "$RATTLE" theorem "${args[@]}" --processor "$processor" --contracts app.contracts \
      --output "$processor.theorem" --antt Lib.antt=proof.antt main.rt
    "$RATTLE" verdict "${args[@]}" --processor "$processor" --cost-report \
      --output "$processor.verdict" "$processor.theorem" >"$processor.tsv"
    awk -F '\t' '
      /^# end 2$/ {ends++}
      /^[0-9]+\t/ {
        if (NF != 12) exit 1
        if ($2 == "app::idle" && $7 == "no-limit" && $9 == "no-limit" && $10 == "no-limit") idle++
        else if ($2 == "app::main" && $3 == 2 && $6 == 2 && $7 == "proved") main++
        else exit 1
      }
      END { if (ends != 1 || idle != 1 || main != 1) exit 1 }
    ' "$processor.tsv"
  done
  echo 'Assembly has no cost claim with either processor setting'
)
assembly_costs
