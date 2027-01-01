#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0

# End-to-end verification of crate-level `#![bounded]`, function-level `#[bounded]` / `#[unbounded]`,
# and AnTT-checked `cost` complexity clauses (`cost steps`, `cost mem_bytes`, `cost space`, `cost`).
source "$(dirname "$0")/steps.sh"
hashes=$LOGIC_HASHES
tracking=(--untracked)
logic=("${libraries[@]}")

run() {
  "$RATTLE" "$1" --crate-name app --library-crates app --threads 8 --output "$work/$1" "${logic[@]}" --logic-hashes "$hashes" "${tracking[@]}" "${@:2}"
}

step_app() {
  run "$@" "$work/main.rt"
}

accept_crate() {
  local label="$1"
  local src="$2"
  printf '%s\n' "$src" > "$work/main.rt"
  step_app contracts
  step_app theorem --contracts "$work/contracts"
  run verdict --mir "$work/theorem"
  echo "PASS bounded positive: $label"
}

refuse_contracts() {
  local label="$1"
  local expected="$2"
  local src="$3"
  printf '%s\n' "$src" > "$work/main.rt"
  if ! fails step_app contracts || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected contracts error with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (contracts): $label"
}

refuse_theorem() {
  local label="$1"
  local expected="$2"
  local src="$3"
  printf '%s\n' "$src" > "$work/main.rt"
  step_app contracts
  if ! fails step_app theorem --contracts "$work/contracts" || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected theorem error with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (theorem): $label"
}

# ---------------------------------------------------------------------------
# A report must describe the linked bodies, including the opt-out.
# Start with tracked inputs. Later checks exercise the separate flags.
tracking=()
cat > "$work/main.rt" <<'END'
#![bounded]
#[unbounded]
fn legacy() -> u64 { 3 }
fn generic<T>(x: u64) -> u64
    cost steps { 32 } cost mem_bytes { 0 } cost space { 128 }
{ x }
fn recorded(x: u64) -> u64
    cost { record { steps = 32; mem_bytes = 0; space = 128 } }
{ x }
struct Inner { n: u64 }
struct Outer { a: Inner, b: u64 }
fn nested(x: Outer) -> Outer
    cost steps { 128 }
    cost mem_bytes { 0 }
    cost space { 256 }
{ x }
fn identity(x: u64) -> u64
    cost steps { x + 2 }
    cost mem_bytes { 0 }
    cost space { 128 }
{ x }
fn store(x: &mut u64)
    cost steps { 64 }
    cost mem_bytes { 8 }
    cost space { 128 }
{ *x = 7; }
fn main() -> u8
    cost steps { 2 }
    cost mem_bytes { 0 }
    cost space { 128 }
{ 0 }
END
step_app contracts
step_app theorem --contracts "$work/contracts"
run verdict --mir --cost-report "$work/theorem" > "$work/report"
grep -qFx '# rattle-cost-v3 x86_64-linux' "$work/report"
grep -qFx '# end 7' "$work/report"
awk -F '\t' 'NR > 1 && $1 ~ /^[0-9]+$/ {
    if (NF != 12 || $11 != "x86_64-linux" || seen["id" $1]++) exit 1
    print $2, $3, $4, $5, $6, $7, $8, $9, $10
}' "$work/report" > "$work/rows"
LC_ALL=C sort "$work/rows" > "$work/sorted"
diff -u - "$work/sorted" <<'END'
app::generic 32 0 128 extra-parameters checked - checked checked
app::identity symbolic 0 128 2 checked no-access proved checked
app::legacy - - - - no-limit - no-limit no-limit
app::main 2 0 128 2 proved no-access proved checked
app::nested 128 0 256 32 proved no-access proved checked
app::recorded 32 0 128 2 proved no-access proved checked
app::store 64 8 128 no-price checked - checked checked
END
refuse_report() {
  if ! fails run verdict --mir --cost-report "${2:-$work/theorem}" > "$work/report" ||
     [[ -s $work/report ]] || ! grep -qF "$1" "$work/errors"; then
    echo "FAIL bounded report ($1)"
    cat "$work/errors"
    exit 1
  fi
}
run typing --untracked "$work/theorem"
refuse_report 'requires tracked' "$work/typing"
echo '// changed' >> "$work/main.rt"
refuse_report 'out of date'
step_app contracts --untracked
step_app theorem --contracts "$work/contracts"
refuse_report 'requires tracked'
step_app contracts
step_app theorem --untracked --contracts "$work/contracts"
refuse_report 'requires tracked'

# A partial theorem with main keeps its proof and drops only the unused body.
cat > "$work/main.rt" <<'END'
#![bounded]
fn other() -> u8 cost steps { 9 } cost mem_bytes { 0 } cost space { 128 } { 3 }
fn main() -> u8 cost steps { 2 } cost mem_bytes { 0 } cost space { 128 } { 7 }
END
step_app contracts
step_app theorem --contracts "$work/contracts"
run verdict --mir --cost-report "$work/theorem" > "$work/report"
grep -qFx '# end 2' "$work/report"
step_app theorem --contracts "$work/contracts" --only main
run verdict --mir --cost-report "$work/theorem" > "$work/report"
grep -qFx '# end 1' "$work/report"
awk -F '\t' '$1 ~ /^[0-9]+$/ { print $2, $3, $4, $5, $6, $7, $8, $9, $10 }' "$work/report" > "$work/rows"
diff -u - "$work/rows" <<'END'
app::main 2 0 128 2 proved no-access proved checked
END

# A read and a caller that pays for both invocations. The declared step
# limit of twice leaves room, while both traffic limits are exact.
cat > "$work/main.rt" <<'END'
#![bounded]
fn load(x: &u64) -> u64
    cost steps { 9 } cost mem_bytes { 8 } cost space { 256 }
{ *x }
fn twice(x: &u64) -> u64
    cost steps { 64 } cost mem_bytes { 16 } cost space { 1024 }
{ load(x) ^ load(x) }
fn main() -> u8
    cost steps { 2 } cost mem_bytes { 0 } cost space { 128 }
{ 0 }
END
step_app contracts
step_app theorem --contracts "$work/contracts"
run verdict --mir --cost-report "$work/theorem" > "$work/report"
awk -F '\t' '$1 ~ /^[0-9]+$/ {
    if (NF != 12 || $11 != "x86_64-linux") exit 1
    print $2, $6, $7, $8, $9, $10, $12
}' "$work/report" | LC_ALL=C sort > "$work/sorted"
diff -u - "$work/sorted" <<'END'
app::load 9 proved joint proved checked 8
app::main 2 proved no-access proved checked 0
app::twice 22 proved joint proved checked 16
END
cat > "$work/main.rt" <<'END'
#![bounded]
fn other() -> u8 cost steps { 9 } cost mem_bytes { 0 } cost space { 128 } { 3 }
fn main() -> u8 cost steps { 1 } cost mem_bytes { 0 } cost space { 128 } { 7 }
END
step_app contracts
if ! fails step_app theorem --contracts "$work/contracts" --only main ||
   ! grep -qF 'main-cost-steps' "$work/errors" || [[ -e $work/theorem ]]; then
  echo 'expected the selected main to exceed its step bound'
  cat "$work/errors"
  exit 1
fi

# Only the local structs mention Option. Check that both steps pull in
# its definition, even when the verdict keeps just a slice of core.
# Both used and bare must be marked unexamined, though one has a cost.
library=core
cat > "$work/core.rt" <<'END'
#[lang = "prelude"] pub mod prelude { pub use crate::option::Option::{self, None, Some}; }
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
pub mod option {
    #[lang = "option"]
    pub enum Option<T> { None, Some(T) }
    pub enum Unused { A, B(u64) }
}
pub fn unused(x: u64) -> u64 { x }
pub fn used(x: u8) -> u8 cost steps { 32 } { x }
pub fn bare() -> u8 { 3 }
END
cat > "$work/main.rt" <<'END'
#![bounded]
struct Inner { n: u64, tag: Option<u8> }
struct Outer { a: Inner, b: u64 }
fn nested(x: Outer) -> Outer
    cost steps { 128 } cost mem_bytes { 0 } cost space { 512 }
{ x }
#[unbounded]
fn outside() -> u8 { core::used(core::bare()) }
fn main() -> u8
    cost steps { 8 } cost mem_bytes { 0 } cost space { 128 }
{ 0 }
END
proof_args=("${logic[@]}" --logic-hashes "$hashes")
step interface core "$work/core.rt"
step contracts core "${proof_args[@]}" "$work/core.rt"
step theorem core "${proof_args[@]}" --sliced --contracts "$work/core.contracts" "$work/core.rt"
deps=(--interface "$work/core.interface" --contracts "$work/core.contracts")
step contracts app "${proof_args[@]}" "${deps[@]}" "$work/main.rt"
step theorem app "${proof_args[@]}" "${deps[@]}" --contracts "$work/app.contracts" "$work/main.rt"
linked=("${proof_args[@]}" --mir "$work/core.theorem" "$work/app.theorem")
step verdict app "${linked[@]}"
step verdict app "${linked[@]}" --cost-report > "$work/report"
grep -qx '# sliced core' "$work/report"
grep -qx '# end 5' "$work/report"
awk -F '\t' '$1 ~ /^[0-9]+$/ { print $2, $7, $9, $10 }' "$work/report" | LC_ALL=C sort > "$work/sorted"
diff -u - "$work/sorted" <<'END'
app::main proved proved checked
app::nested proved proved checked
app::outside no-limit no-limit no-limit
core::bare not-examined not-examined not-examined
core::used not-examined not-examined not-examined
END
# A definition of low::f and the helper it uses are in a lower layer.
# Both layers must contribute to the same report.
cat > "$work/low.rt" <<'END'
#![total]
unsafe extern "Rattle" { pub safe fn f() -> u8; }
END
cat > "$work/main.rt" <<'END'
#![total]
fn main() -> u8 cost steps { 2 } { 0 }
#[unsafe(defines(low::f))]
fn f() -> u8 { one() }
fn one() -> u8 cost steps { 2 } { 1 }
END
step interface low "$work/low.rt"
step contracts low "${proof_args[@]}" "$work/low.rt"
step theorem low "${proof_args[@]}" --contracts "$work/low.contracts" "$work/low.rt"
deps=(--interface "$work/low.interface" --contracts "$work/low.contracts")
step contracts app "${proof_args[@]}" "${deps[@]}" "$work/main.rt"
step theorem app "${proof_args[@]}" "${deps[@]}" --contracts "$work/app.contracts" "$work/main.rt"
step verdict app "${proof_args[@]}" --cost-report --mir "$work/low.theorem" "$work/app.theorem" > "$work/report"
grep -qx '# end 3' "$work/report"
awk -F '\t' '$1 ~ /^[0-9]+$/ { print $2, $3, $6, $7 }' "$work/report" | LC_ALL=C sort > "$work/sorted"
diff -u - "$work/sorted" <<'END'
app::main 2 2 proved
app::one 2 2 proved
low::extern-f - - no-limit
END
# A helper from a dependency has a separate proof module. Use its
# proved count at a direct call from the next crate.
(
cat >"$work/reader.rt" <<'END'
#![bounded]
pub fn fetch(x: &u64) -> u64
    cost steps { 9 } cost mem_bytes { 8 } cost space { 256 }
{ *x }
END
cat >"$work/forward.rt" <<'END'
#![bounded]
fn forward(x: &u64) -> u64
    cost steps { 11 } cost mem_bytes { 8 } cost space { 512 }
{ reader::fetch(x) }
fn main() -> u8 cost steps { 2 } { 0 }
END
step interface reader "$work/reader.rt"
step contracts reader "${proof_args[@]}" "$work/reader.rt"
step theorem reader "${proof_args[@]}" --contracts "$work/reader.contracts" "$work/reader.rt"
deps=(--interface "$work/reader.interface" --contracts "$work/reader.contracts")
step contracts forward "${proof_args[@]}" "${deps[@]}" "$work/forward.rt"
step theorem forward "${proof_args[@]}" "${deps[@]}" --contracts "$work/forward.contracts" "$work/forward.rt"
step verdict forward "${proof_args[@]}" --cost-report --mir "$work/reader.theorem" "$work/forward.theorem" > "$work/report"
awk -F '\t' '$1 ~ /^[0-9]+$/ {
  if (NF != 12 || $11 != "x86_64-linux") exit 1
  print $2, $3, $4, $6, $7, $8, $9, $12
}' "$work/report" | LC_ALL=C sort >"$work/cross"
diff -u - "$work/cross" <<'END'
forward::forward 11 8 11 proved joint proved 8
forward::main 2 - 2 proved no-access no-limit 0
reader::fetch 9 8 9 proved joint proved 8
END
)

# The compiler and AnTT must agree on each conversion, including whether
# it has a price at all. Lowering emits rounding_cast only in strict mode.
# lab/cost/Casts.antt exercises the any_nan refusal directly.
(
  work="$work/conversions"
  mkdir -p "$work"
  cat > "$work/casts.rt" <<'END'
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
#[intrinsic = "truncating_cast"]
fn truncating_cast<From, To>(value: From) -> To;
#[intrinsic = "saturating_cast"]
fn saturating_cast<From, To>(value: From) -> To;
#[intrinsic = "rounding_cast"]
fn rounding_cast<From, To>(value: From) -> To;
#[intrinsic = "bit_cast"]
fn bit_cast<From, To>(value: From) -> To;

fn widen(x: u8) -> u32 cost steps { 2 } { x as u32 }
fn truncate(x: u32) -> u8 cost steps { 2 } { truncating_cast(x) }
fn saturate(x: f32) -> i32 cost steps { 2 } { saturating_cast(x) }
fn round(x: u32) -> f32 cost steps { 2 } { rounding_cast(x) }
fn bits(x: u32) -> f32 cost steps { 2 } { bit_cast(x) }
fn main() -> u8 cost steps { 2 } { 0 }
END
  cat > "$work/proof.antt" <<'END'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
from Rattle.core.crate.needs use widen-cast-result-goal
pub widen-cast-result {𝓁} : widen-cast-result-goal {𝓁}
widen-cast-result known = grind_qf
END
  step contracts core "${proof_args[@]}" "$work/casts.rt"
  step theorem core "${proof_args[@]}" --contracts "$work/core.contracts" \
    --antt "Lib.antt=$work/proof.antt" "$work/casts.rt"
  step verdict core "${proof_args[@]}" --cost-report --mir "$work/core.theorem" > "$work/report"
  awk -F '\t' '$1 ~ /^[0-9]+$/ { print $2, $3, $6, $7 }' "$work/report" | LC_ALL=C sort > "$work/sorted"
  diff -u - "$work/sorted" <<'END'
core::bits 2 2 proved
core::main 2 2 proved
core::round 2 2 proved
core::saturate 2 2 proved
core::truncate 2 2 proved
core::widen 2 2 proved
END
)
tracking=(--untracked)
echo "PASS bounded report: complete layers, stale source, untracked inputs and sliced theorem"

# A public proof request is binding. A typo or unsupported declaration
# must fail, even if the ordinary price rule could handle this function.
cat > "$work/main.rt" <<'END'
#![bounded]
pub fn scalar(x: u64) -> u64
    cost steps { 32 } cost mem_bytes { 0 } cost space { 128 }
{ x }
pub fn incomplete(x: u64) -> u64 cost steps { 32 } { x }
pub fn generic<T>(x: u64) -> u64
    cost steps { 32 } cost mem_bytes { 0 } cost space { 128 }
{ x }
pub fn recorded(x: u64) -> u64
    cost { record { steps = 32; mem_bytes = 0; space = 128 } }
{ x }
fn main() -> u8 cost steps { 2 } cost mem_bytes { 0 } cost space { 128 } { 0 }
END
step_app contracts
reject_loop_proof() {
  local name=$1 expected=$2
  cat > "$work/Lib.antt" <<END
from Prim.Native.Nat use ℕ
abbrev pub $name-loop-proof : ℕ
$name-loop-proof = 5
END
  if ! fails step_app theorem --contracts "$work/contracts" --antt "Lib.antt=$work/Lib.antt" ||
      ! grep -qF "$expected" "$work/errors"; then
    echo "FAIL bounded loop proof ($name)"
    cat "$work/errors"
    exit 1
  fi
}
reject_loop_proof missing "no selected function for missing-loop-proof"
for function_name in generic recorded incomplete; do
  reject_loop_proof "$function_name" "$function_name-loop-proof needs a monomorphic function"
done
for function_name in scalar main; do
  reject_loop_proof "$function_name" "$function_name-loop-proof needs exactly two parameters, &[u8] followed by &mut [u8]"
done
echo "PASS bounded loop proof requests: unknown function, extra parameters, combined and incomplete clauses, scalar and main"

# Positive controls
# ---------------------------------------------------------------------------

# The event count is independent of what an author can prove about a
# particular call. Removing the generated check must lose this diagnostic.
for restriction in 'requires { ⊥ }' 'ghost g: { ⊥ }'; do
  source_text="#![bounded]
fn helper(x: u64) -> u64
    $restriction
    cost steps { 2 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    x ^ 1
}
fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    0
}"
  accept_crate "literal steps with $restriction" "$source_text"
  refuse_theorem "short by one with $restriction" \
    'cannot prove the step limit of 1 on x86-64: the event rule gives 2 for `helper-cost-steps`' \
    "${source_text/steps \{ 2/steps \{ 1}"
done

# 1. Crate-level #![bounded] with concrete steps/mem_bytes/space across helper call.
accept_crate "concrete_helper_and_main" '
#![bounded]

fn helper(x: u64) -> u64
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    x ^ 1
}

fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let v = helper(41);
    if v == 40 { 0 } else { 1 }
}
'

# 2. Parametric compositional cost: f(n) calls h(n) twice; AnTT proves 2*(n+12) + body <= 2*n + 64.
accept_crate "parametric_compositional_calls" '
#![bounded]

fn h(n: u64) -> u64
    cost steps { n + 12 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    n
}

fn f(n: u64) -> u64
    cost steps { 2 * n + 64 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let a = h(n);
    let b = h(n);
    if a == b { a } else { 0 }
}

fn main() -> u8
    cost steps { 128 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = f(10);
    0
}
'

# 3. Plain 3-field `cost { record { steps = ..; mem_bytes = ..; space = .. } }` syntax.
accept_crate "plain_cost_record" '
#![bounded]

fn main() -> u8
    cost { record { steps = 32; mem_bytes = 0; space = 128 } }
{
    7
}
'

# 4. Opt-out #[unbounded] function in #![bounded] crate (not called by bounded functions) +
#    contextual `cost` variable name works cleanly in non-bounded code.
accept_crate "unbounded_opt_out_and_contextual_cost_name" '
#![bounded]

#[unbounded]
fn legacy() -> u64 {
    let cost: u64 = 3;
    cost
}

fn main() -> u8
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    0
}
'

# ---------------------------------------------------------------------------
# Adversarial negative controls (MFIC)
# ---------------------------------------------------------------------------

# N1. Missing cost clause inside #![bounded] crate is refused.
refuse_contracts "missing_cost_in_bounded_crate" "must declare a \`cost\` clause" '
#![bounded]
fn main() -> u8 { 0 }
'

# N2. Missing cost clause on explicitly #[bounded] function is refused.
refuse_contracts "missing_cost_on_bounded_fn" "must declare a \`cost\` clause" '
#[bounded]
fn f(x: u64) -> u64 { x }
fn main() -> u8 { 0 }
'

# N3. Calling #[unbounded] callee from bounded function is refused.
refuse_theorem "calling_unbounded_callee" "calls unbounded function" '
#![bounded]

#[unbounded]
fn raw() -> u8 { 1 }

fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    raw()
}
'

# N4. Lying about `cost steps { 0 }` is refused by AnTT!
refuse_theorem "false_steps_bound_0" "main-cost-steps" '
#![bounded]
fn main() -> u8
    cost steps { 0 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    7
}
'

# N5. Lying about parametric composition (f calls h(n) twice with cost n+12, but claims n+100) is refused by AnTT on `fn f` (not `h`)!
refuse_theorem "false_parametric_composition" "fn f(n: u64)" '
#![bounded]

fn h(n: u64) -> u64
    cost steps { n + 12 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    n
}

fn f(n: u64) -> u64
    cost steps { n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let a = h(n);
    let b = h(n);
    if a == b { a } else { 0 }
}

fn main() -> u8
    cost steps { 256 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = f(1);
    0
}
'

# N6. Hold the step limit at the cost of the struct copies when testing
# space. A second control lowers only the step limit.
big_struct='
#![bounded]
struct Big { a: u64, b: u64, c: u64, d: u64 }
fn main() -> u8
    cost steps { 75 }
    cost mem_bytes { 128 }
    cost space { 512 }
{
    let s = Big { a: 1, b: 2, c: 3, d: 4 };
    let Big { a, b, c, d } = s;
    if (a ^ b ^ c ^ d) == 0 { 0 } else { 1 }
}
'
accept_crate "struct_copies" "$big_struct"
refuse_theorem "false_space_bound_0" "main-cost-space" "${big_struct/512/0}"
refuse_theorem "short_struct_copy_steps" "main-cost-steps" "${big_struct/75/74}"

# N7. Missing dimension on callee: caller checks `cost space`, callee only declared `cost steps` -> refused!
refuse_theorem "missing_callee_dimension" "has no \`cost space\` clause" '
#![bounded]

fn helper() -> u8
    cost steps { 16 }
{
    1
}

fn main() -> u8
    cost steps { 64 }
    cost space { 256 }
{
    helper()
}
'

# N9. Uncertified loop (infinite `loop {}`) inside bounded function is refused fail-closed.
refuse_theorem "loop_in_bounded_fn" "contains a loop" '
#![bounded]
fn main() -> u8
    cost steps { 1000 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    loop {}
}
'

# N10. Ill-typed `cost steps { true }` (Bool instead of ℕ) is refused by AnTT at contracts step!
refuse_contracts "ill_typed_cost_steps" "ℕ" '
#![bounded]
fn main() -> u8
    cost steps { true }
{
    0
}
'

# N11. Unknown cost dimension `cost bogus { 1 }` is refused at theorem step (matching upstream refusals.sh).
refuse_theorem "unknown_cost_dimension" "clause" '
fn main() -> u8
    cost bogus { 1 }
{
    0
}
'

# N12 (Opus M1). `#![bounded]` with ONLY `cost space` (omitting `cost steps`) is refused.
refuse_contracts "missing_steps_in_bounded_crate" "with \`steps\`" '
#![bounded]
fn main() -> u8
    cost space { 128 }
{
    0
}
'

# N13 (Opus H3). Lying in plain `cost { record { steps = ..; mem_bytes = ..; space = .. } }` is refused by AnTT!
refuse_theorem "false_plain_cost_record" "main-cost" '
#![bounded]
fn main() -> u8
    cost { record { steps = 0; mem_bytes = 0; space = 128 } }
{
    7
}
'

# N14 (Opus H3). Lying about `cost mem_bytes { 0 }` when dereferencing/storing via mutable reference is refused by AnTT!
refuse_theorem "false_mem_bytes_bound" "bump-cost-mem_bytes" '
#![bounded]
fn bump(p: &mut u64)
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    *p = 7;
}
fn main() -> u8
    cost steps { 128 }
    cost mem_bytes { 64 }
    cost space { 256 }
{
    let mut x: u64 = 1;
    bump(&mut x);
    if x == 7 { 0 } else { 1 }
}
'

# N15 (Opus C1). Generic bounded function measuring `T` is refused fail-closed (never aliases term 0).
refuse_theorem "generic_type_param_size_refused" "generic type parameter" '
#![bounded]
fn keep<T>(x: T) -> T
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    let _pad: u8 = 0;
    x
}
fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    keep(0u8)
}
'

# N16 (Opus C3). Padded struct `P { a: u8, b: u64 }` (16B real, 9B naive) and multi-variant enum `E { A(u64), B(u64) }` (16B real, 8B naive) and `#[repr(align(4096))]` (4096B real, 1B naive) are NOT undercounted!
refuse_theorem "padded_align_4096_not_undercounted" "main-cost-space" '
#![bounded]
#[repr(align(4096))]
struct Page(u8);
fn main() -> u8
    cost steps { 10000 }
    cost mem_bytes { 10000 }
    cost space { 4095 }
{
    let p = Page(7);
    let Page(v) = p;
    v
}
'

# N16b (Opus Issue 2 & 4). Non-vacuous wide-discriminant enum test:
# `enum Wide { A = 0, B = 1099511627776 }` needs an 8-byte tag (not 1-byte).
# `FourWide` is 32B real (vs 4B if only variant_count=2 were used). `space { 31 }` MUST FAIL!
refuse_theorem "enum_wide_discriminant_8b_tag_not_undercounted" "use_wide-cost-space" '
#![bounded]
enum Wide { A = 0, B = 1099511627776 }
struct FourWide { a: Wide, b: Wide, c: Wide, d: Wide }
fn use_wide(w: FourWide) -> u8
    cost steps { 256 }
    cost mem_bytes { 256 }
    cost space { 31 }
{
    let FourWide { a, b, c, d } = w;
    let x: u8 = match a { Wide::A => 0, Wide::B => 1 };
    let y: u8 = match b { Wide::A => 0, Wide::B => 1 };
    let z: u8 = match c { Wide::A => 0, Wide::B => 1 };
    let t: u8 = match d { Wide::A => 0, Wide::B => 1 };
    x | y | z | t
}
fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    0
}
'

# N19 (Opus Issue 1). Large O(N) field extraction (`Extract` + `Return`) cannot claim O(1) steps!
refuse_theorem "large_extract_and_return_not_o1" "take-cost-steps" '
#![bounded]
struct Chunk64 { a: u64, b: u64, c: u64, d: u64, e: u64, f: u64, g: u64, h: u64 }
struct Big { c: Chunk64, tag: u8 }
fn take(s: Big) -> Chunk64
    cost steps { 16 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let Big { c, tag } = s;
    let _ = tag;
    c
}
fn main() -> u8
    cost steps { 16 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    0
}
'

# N21 (Opus Issue 4). Exact N / N-1 boundary pair for `cost mem_bytes` (`*p = 7` writes 8 bytes).
accept_crate "exact_mem_bytes_tight_pass" '
#![bounded]
fn poke(p: &mut u64)
    cost steps { 64 }
    cost mem_bytes { 8 }
    cost space { 128 }
{
    *p = 7;
}
fn main() -> u8
    cost steps { 128 }
    cost mem_bytes { 64 }
    cost space { 256 }
{
    let mut x: u64 = 1;
    poke(&mut x);
    if x == 7 { 0 } else { 1 }
}
'

refuse_theorem "exact_mem_bytes_tight_minus_one_fail" "poke-cost-mem_bytes" '
#![bounded]
fn poke(p: &mut u64)
    cost steps { 64 }
    cost mem_bytes { 7 }
    cost space { 128 }
{
    *p = 7;
}
fn main() -> u8
    cost steps { 128 }
    cost mem_bytes { 64 }
    cost space { 256 }
{
    let mut x: u64 = 1;
    poke(&mut x);
    if x == 7 { 0 } else { 1 }
}
'

# N17 (Opus C4). `u64::MAX` step bound does NOT saturate (`1 + u64::MAX <= u64::MAX` is FALSE in AnTT!).
refuse_theorem "no_u64_max_saturation_bypass" "main-cost-steps" '
#![bounded]
fn h() -> u8
    cost steps { 18446744073709551615 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    1
}
fn main() -> u8
    cost steps { 18446744073709551615 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    h()
}
'

# N18 (Opus H3). Tight exact N / N-1 boundary checks on BOTH `cost steps` (7 vs 6) and `cost space` (96 vs 95).
accept_crate "exact_steps_and_space_tight_pass" '
#![bounded]
fn main() -> u8
    cost steps { 7 }
    cost mem_bytes { 0 }
    cost space { 96 }
{
    let a: u64 = 3;
    let b: u64 = a ^ 5;
    let c: u64 = b ^ 9;
    if c == 15 { 0 } else { 1 }
}
'

refuse_theorem "exact_steps_tight_minus_one_fail" "main-cost-steps" '
#![bounded]
fn main() -> u8
    cost steps { 6 }
    cost mem_bytes { 0 }
    cost space { 96 }
{
    let a: u64 = 3;
    let b: u64 = a ^ 5;
    let c: u64 = b ^ 9;
    if c == 15 { 0 } else { 1 }
}
'

refuse_theorem "exact_space_tight_minus_one_fail" "main-cost-space" '
#![bounded]
fn main() -> u8
    cost steps { 7 }
    cost mem_bytes { 0 }
    cost space { 95 }
{
    let a: u64 = 3;
    let b: u64 = a ^ 5;
    let c: u64 = b ^ 9;
    if c == 15 { 0 } else { 1 }
}
'

# 19 (Dogfood Bug #2). Concrete fixed-size arrays `[u8; 4]` and concrete generic aggregates work in `#![bounded]`.
accept_crate "concrete_fixed_arrays_and_generic_aggregates" '
#![bounded]
struct Pair<A, B> {
    first: A,
    second: B,
}
fn ret_pair(b: u8) -> Pair<u8, u64>
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    Pair { first: b, second: 42 }
}
fn ret_array(b: u8) -> [u8; 4]
    cost steps { 64 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    [b, b, b, b]
}
fn main() -> u8
    cost steps { 150 }
    cost mem_bytes { 5 }
    cost space { 268 }
{
    let Pair { first, second } = ret_pair(5);
    let a = ret_array(first);
    if a[0] == 5 && second == 42 { 0 } else { 1 }
}
'

# 20 (Dogfood Bug #1). `--trial --only helper` works on multi-function `#![bounded]` crates.
cat > "$work/main.rt" <<'END'
#![bounded]
fn helper(x: u64) -> u64
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    x ^ 1
}
fn other(x: u64) -> u64
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    x ^ 2
}
fn main() -> u8
    cost steps { 128 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    if helper(1) == 0 && other(2) == 0 { 0 } else { 1 }
}
END
step_app contracts
step_app theorem --contracts "$work/contracts" --trial --only helper
echo "PASS bounded positive: trial_only_filtering"

# 21 (UX diagnostics). Failed cost bound prints structured declared vs computed MIR breakdown,
# per-callee contributions (`(2x)`), and AnTT counterexample/refusal.
cat > "$work/main.rt" <<'END'
#![bounded]
fn h(n: u64) -> u64
    cost steps { n + 12 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    n
}
fn f(n: u64) -> u64
    cost steps { n + 50 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let a = h(n);
    let b = h(n);
    if a == b { a } else { 0 }
}
fn main() -> u8
    cost steps { 256 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = f(1);
    0
}
END
step_app contracts
if ! fails step_app theorem --contracts "$work/contracts"; then
  echo "FAIL bounded diagnostic: expected f to fail cost steps"
  exit 1
fi
for needle in \
  "cost bound violated for \`app::f\` (\`cost steps\`)" \
  "declared \`cost steps\`: n + 50" \
  "computed MIR steps:" \
  "per-callee breakdown:" \
  "(2x): declared \`steps\` = n + 12" \
  "antt refusal / counterexample:"; do
  if ! grep -qF -- "$needle" "$work/errors"; then
    echo "FAIL bounded diagnostic: missing expected text: $needle"
    cat "$work/errors"
    exit 1
  fi
done
echo "PASS bounded diagnostic: structured_per_callee_cost_breakdown"

# ---------------------------------------------------------------------------
# Phase 3 (Codex P1-2): Certified counting loops, nested loops, decreasing
# self-recursion, and audited O(1) `core` slice/integer leaf primitives.
# ---------------------------------------------------------------------------

cat > "$work/default_proofs.antt" <<'END'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
pub from native.List use lengths as default_tactic
END

accept_crate_with_tactic() {
  local label="$1"
  local src="$2"
  printf '%s\n' "$src" > "$work/main.rt"
  step_app contracts
  step_app theorem --contracts "$work/contracts" --antt "Lib.antt=$work/default_proofs.antt"
  echo "PASS bounded positive: $label"
}

refuse_theorem_with_tactic() {
  local label="$1"
  local expected="$2"
  local src="$3"
  printf '%s\n' "$src" > "$work/main.rt"
  step_app contracts
  if ! fails step_app theorem --contracts "$work/contracts" --antt "Lib.antt=$work/default_proofs.antt" || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected theorem error with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (theorem): $label"
}

# A loop in a bounded function has to come with a measure that AnTT checks. These take the
# definitions that belong in Invariants.antt as their third argument.
write_invariants() {
  printf 'from RattleGenerated.Prelude use ThisTarget, ◌-◌, ◌≤◌\nmod invariants ⦃this_target : ThisTarget⦄ where\n%s\n' "$1" > "$work/Invariants.antt"
}

accept_crate_with_measures() {
  local label="$1"
  write_invariants "$2"
  printf '%s\n' "$3" > "$work/main.rt"
  step_app contracts
  step_app theorem --contracts "$work/contracts" --antt "Invariants.antt=$work/Invariants.antt" --antt "Lib.antt=$work/default_proofs.antt"
  echo "PASS bounded positive: $label"
}

refuse_theorem_with_measures() {
  local label="$1"
  local expected="$2"
  write_invariants "$3"
  printf '%s\n' "$4" > "$work/main.rt"
  step_app contracts
  if ! fails step_app theorem --contracts "$work/contracts" --antt "Invariants.antt=$work/Invariants.antt" --antt "Lib.antt=$work/default_proofs.antt" || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected theorem error with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (theorem): $label"
}

# P22. Certified counting loops: constant step limit 32, parametric `while i < n`,
#      countdown `while i > 0`, nested O(n * m) loop with O(1) space, and
#      decreasing direct self-recursion `rec_xor(n - 1)`.
accept_crate_with_measures "certified_loops_nested_countdown_and_decreasing_rec" '
use Rattle.app.crate.given as given
from Rattle.app.crate.given use countdown-given, nested-given, sum_const_exact-given, sum_param-given

abbrev pub sum_const_exact {𝓁} : sum_const_exact-given {𝓁, _}
sum_const_exact = record { loop-i = λ now. now.i ≤ 5; loop-i-measure = λ now. 5 - now.i; }

abbrev pub sum_param {𝓁} : sum_param-given {𝓁, _}
sum_param = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }

abbrev pub countdown {𝓁} : countdown-given {𝓁, _}
countdown = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.i; }

abbrev pub nested {𝓁} : nested-given {𝓁, _}
nested = record {
  loop-i = λ now. now.i ≤ now.n;
  loop-i-measure = λ now. now.n - now.i;
  loop-j = λ now. now.j ≤ now.m;
  loop-j-measure = λ now. now.m - now.j;
}
abbrev pub rec_xor-size {𝓁} : given.rec_xor-size-type {𝓁}
rec_xor-size n = n
' '
#![bounded]

#[total]
fn sum_const_exact() -> u64
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    let mut i: u64 = 0;
    let mut acc: u64 = 0;
    while i < 5 {
        acc = acc ^ i;
        i = i + 1;
    }
    acc
}

#[total]
fn sum_param(n: u64) -> u64
    requires { n < 1000000 }
    cost steps { 12 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    let mut i: u64 = 0;
    let mut acc: u64 = 0;
    while i < n {
        acc = acc ^ i;
        i = i + 1;
    }
    acc
}

#[total]
fn countdown(n: u64) -> u64
    cost steps { 12 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    let mut i: u64 = n;
    let mut acc: u64 = 0;
    while i > 0 {
        acc = acc ^ i;
        i = i - 1;
    }
    acc
}

#[total]
fn nested(n: u64, m: u64) -> u64
    requires { n < 1000 }
    requires { m < 1000 }
    cost steps { 20 * n * m + 30 * n + 40 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = 0;
    let mut acc: u64 = 0;
    while i < n {
        let mut j: u64 = 0;
        while j < m {
            acc = acc ^ (i + j);
            j = j + 1;
        }
        i = i + 1;
    }
    acc
}

#[total]
fn rec_xor(n: u64) -> u64
    cost steps { 20 * n + 20 }
    cost mem_bytes { 0 }
    cost space { 128 * n + 128 }
{
    if n == 0 {
        0
    } else {
        n ^ rec_xor(n - 1)
    }
}

fn main() -> u8
    cost steps { 600 }
    cost mem_bytes { 0 }
    cost space { 1024 }
{
    if sum_const_exact() == 4 && sum_param(3) == 3 && countdown(3) == 0 && nested(2, 2) == 0 && rec_xor(3) == 0 { 0 } else { 1 }
}
'

# N8. Decreasing recursion with a lying constant step bound is refused by AnTT strong induction.
refuse_theorem_with_measures "recursive_bounded_fn" "cost bound violated for \`app::rec\` (\`cost steps\`)" '
use Rattle.app.crate.given as given
abbrev pub rec-size {𝓁} : given.rec-size-type {𝓁}
rec-size n = n
' '
#![bounded]

#[total]
fn rec(n: u64) -> u64
    requires { n < 100 }
    cost steps { 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    if n == 0 { 0 } else { rec(n - 1) }
}

fn main() -> u8
    cost steps { 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = rec(3);
    0
}
'

# N57. A recursive function that the recognizer accepts still has to be proved to end.
refuse_theorem_with_tactic "recursion_without_total_refused" "calls itself, so it has to be" '
#![bounded]

fn rec(n: u64) -> u64
    requires { n < 100 }
    cost steps { 10 * n + 10 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    if n == 0 { 0 } else { rec(n - 1) }
}

fn main() -> u8
    cost steps { 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = rec(3);
    0
}
'

# N23. Tight N - 1 = 31 steps on certified loop `sum_const_exact` MUST fail!
refuse_theorem_with_measures "loop_tight_steps_n_minus_1_fails" "cost bound violated for \`app::sum_const_exact\` (\`cost steps\`)" '
from Rattle.app.crate.given use sum_const_exact-given
abbrev pub sum_const_exact {𝓁} : sum_const_exact-given {𝓁, _}
sum_const_exact = record { loop-i = λ now. now.i ≤ 5; loop-i-measure = λ now. 5 - now.i; }
' '
#![bounded]
#[total]
fn sum_const_exact() -> u64
    cost steps { 31 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    let mut i: u64 = 0;
    let mut acc: u64 = 0;
    while i < 5 {
        acc = acc ^ i;
        i = i + 1;
    }
    acc
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } {
    if sum_const_exact() == 4 { 0 } else { 1 }
}
'

# The five back edges in mix are charged on every recursive call.
# The recursive path needs 31 steps on top of the next call's allowance.
mix_invariants='
use Rattle.app.crate.given as given
abbrev pub mix {𝓁} : given.mix-given {𝓁, _}
mix = record { loop-i = λ now. now.i ≤ 5; loop-i-measure = λ now. 5 - now.i; }
abbrev pub mix-size {𝓁} : given.mix-size-type {𝓁}
mix-size n = n
'
mix_program='
#![bounded]
#[total]
fn mix(n: u64) -> u64
    cost steps { 31 * n + 64 }
    cost mem_bytes { 0 }
    cost space { 128 * n + 128 }
{
    let mut i: u64 = 0;
    while i < 5 {
        i = i + 1;
    }
    if n == 0 {
        i
    } else {
        i ^ mix(n - 1)
    }
}

fn main() -> u8
    cost steps { 600 }
    cost mem_bytes { 0 }
    cost space { 1024 }
{
    if mix(1) == 0 { 0 } else { 1 }
}
'
accept_crate_with_measures "turns_in_recursive_function" "$mix_invariants" "$mix_program"
refuse_theorem_with_measures "one_step_short_per_call" \
  'cost bound violated for `app::mix` (`cost steps`)' "$mix_invariants" "${mix_program/31/30}"

# N24. Conditional loop increment MUST be refused.
refuse_theorem_with_tactic "loop_conditional_increment_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(flag: bool) -> u64 cost steps { 200 } cost mem_bytes { 0 } cost space { 128 } {
    let mut i: u64 = 0;
    while i < 5 { if flag { i = i + 1; } }
    i
}
fn main() -> u8 cost steps { 300 } cost mem_bytes { 0 } cost space { 256 } { let _ = f(true); 0 }
'

# N25. Counter reset inside loop MUST be refused.
refuse_theorem_with_tactic "loop_counter_reset_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(flag: bool) -> u64 cost steps { 200 } cost mem_bytes { 0 } cost space { 128 } {
    let mut i: u64 = 0;
    while i < 5 { if flag { i = 0; } i = i + 1; }
    i
}
fn main() -> u8 cost steps { 300 } cost mem_bytes { 0 } cost space { 256 } { let _ = f(false); 0 }
'

# N26. Aliased counter (`&mut i`) MUST be refused.
refuse_theorem_with_tactic "loop_aliased_counter_refused" "header bound could not be certified statically" '
#![bounded]
fn bump(p: &mut u64) cost steps { 16 } cost mem_bytes { 0 } cost space { 64 } { *p = 0; }
fn f() -> u64 cost steps { 200 } cost mem_bytes { 0 } cost space { 128 } {
    let mut i: u64 = 0;
    while i < 5 { bump(&mut i); i = i + 1; }
    i
}
fn main() -> u8 cost steps { 300 } cost mem_bytes { 0 } cost space { 256 } { let _ = f(); 0 }
'

# N27. Mutated loop upper bound MUST be refused.
refuse_theorem_with_tactic "loop_mutated_limit_refused" "header bound could not be certified statically" '
#![bounded]
fn f(mut n: u64) -> u64 cost steps { 20 * n + 200 } cost mem_bytes { 0 } cost space { 128 } {
    let mut i: u64 = 0;
    while i < n { n = n + 1; i = i + 1; }
    i
}
fn main() -> u8 cost steps { 400 } cost mem_bytes { 0 } cost space { 256 } { let _ = f(3); 0 }
'

# N28. Inner loop mutating outer counter MUST be refused.
refuse_theorem_with_tactic "loop_inner_mutates_outer_counter_refused" "inner loop that mutates an outer loop counter" '
#![bounded]
fn f(n: u64) -> u64 requires { n < 100 } cost steps { 50 * n * n + 100 } cost mem_bytes { 0 } cost space { 256 } {
    let mut i: u64 = 0;
    while i < n {
        let mut j: u64 = 0;
        while j < n { i = 0; j = j + 1; }
        i = i + 1;
    }
    i
}
fn main() -> u8 cost steps { 400 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3); 0 }
'

# N29. Signed integer loop counter MUST be refused.
refuse_theorem_with_tactic "loop_signed_counter_refused" "counter is not an unsigned integer" '
#![bounded]
fn f() -> i64 cost steps { 200 } cost mem_bytes { 0 } cost space { 128 } {
    let mut i: i64 = 0;
    while i < 5 { i = i + 1; }
    i
}
fn main() -> u8 cost steps { 300 } cost mem_bytes { 0 } cost space { 256 } { let _ = f(); 0 }
'

# N30. Non-decreasing direct recursion MUST be refused.
refuse_theorem_with_tactic "rec_non_decreasing_refused" "is recursive without a proved decreasing bound" '
#![bounded]
fn rec_bad(n: u64) -> u64 cost steps { 20 * n + 20 } cost mem_bytes { 0 } cost space { 128 * n + 128 } {
    if n == 0 { 0 } else { rec_bad(n) }
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = rec_bad(3); 0 }
'

# N31. Mutual recursion MUST be refused.
refuse_theorem_with_tactic "rec_mutual_refused" "is mutually recursive without a proved step bound" '
#![bounded]
fn even(n: u64) -> u64 cost steps { 20 * n + 20 } cost mem_bytes { 0 } cost space { 128 * n + 128 } {
    if n == 0 { 1 } else { odd(n - 1) }
}
fn odd(n: u64) -> u64 cost steps { 20 * n + 20 } cost mem_bytes { 0 } cost space { 128 * n + 128 } {
    if n == 0 { 0 } else { even(n - 1) }
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = even(3); 0 }
'

# P23 + N32. Audited O(1) `core` slice/int leaves (`bytes.len()`, `bytes[i]`, `wrapping_add`):
#            exact symbolic `mem_bytes = length bytes.now` passes, `mem_bytes = 0` fails!
library=core
core_dir=$(dirname "$0")/../../library/core
step logic core "${libraries[@]}" --logic-hashes "$hashes"
step interface core "$core_dir/src/lib.rt"
step contracts core "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  "$core_dir/src/lib.rt" \
  $(find -L "$core_dir/specs" -name '*.antt' -printf '--antt %P=%p\n') \
  $(find -L "$core_dir/proofs" -path '*/proofs/Impls*.antt' -printf '--antt ../proofs/%P=%p\n')

cat > "$work/core_proofs.antt" <<'END'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where
pub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic
END

refuse_core_contracts() {
  local label="$1"
  local expected="$2"
  printf '%s\n' "$3" > "$work/main.rt"
  if ! fails "$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/refused.c" \
    "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
    --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/main.rt" || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected contracts error with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (contracts): $label"
}

# N20 (Opus Issue 3). `async fn` with `cost` clause or bare in `#![bounded]` crate is refused fail-closed!
refuse_core_contracts "async_fn_cost_refused" "are not yet supported on async functions" '
#![bounded]
async fn spin() -> u8
    cost steps { 100 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    loop {}
}
fn main() -> u8
    cost steps { 16 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    0
}
'

refuse_core_contracts "async_fn_bare_in_bounded_crate_refused" "(async functions are not yet cost-checked)" '
#![bounded]
async fn spin() -> u8 {
    loop {}
}
fn main() -> u8
    cost steps { 16 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    0
}
'

write_invariants '
from RattleGenerated.Prelude use length
from Rattle.app.crate.given use adler_like-given
abbrev pub adler_like {𝓁} : adler_like-given {𝓁, _}
adler_like = record { loop-i = λ now. now.i ≤ length now.args.bytes.now; loop-i-measure = λ now. now.n - now.i; }
'
install -m 644 "$work/Invariants.antt" "$work/slice_invariants.antt"

cat > "$work/slice_ok.rt" <<'END'
#![bounded]
#[total]
fn adler_like(bytes: &[u8]) -> u64
    requires { length bytes.now < 1000000 }
    cost steps { 40 * (length bytes.now) + 40 }
    cost mem_bytes { length bytes.now }
    cost space { 256 }
{
    let n = bytes.len();
    let mut i: usize = 0;
    let mut acc: u64 = 1;
    while i < n {
        acc = acc.wrapping_add(bytes[i] as u64);
        i = i + 1;
    }
    acc
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { 0 }
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/slice_ok.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/slice_ok.rt"
"$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/slice_ok.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/slice_ok.c" \
  --antt "Invariants.antt=$work/slice_invariants.antt" --antt "Lib.antt=$work/core_proofs.antt" "$work/slice_ok.rt"
echo "PASS bounded positive: core_slice_adler_exact_mem_bytes"

sed 's/cost mem_bytes { length bytes.now }/cost mem_bytes { 0 }/' "$work/slice_ok.rt" > "$work/slice_bad.rt"
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/slice_bad.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/slice_bad.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/slice_bad.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/slice_bad.c" \
  --antt "Invariants.antt=$work/slice_invariants.antt" --antt "Lib.antt=$work/core_proofs.antt" "$work/slice_bad.rt" || \
  ! grep -qF -- "cost bound violated for \`app::adler_like\` (\`cost mem_bytes\`)" "$work/errors"; then
  echo "FAIL bounded negative (core_slice_adler_mem_bytes_0): expected mem_bytes violation"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): core_slice_adler_mem_bytes_0"

# ---------------------------------------------------------------------------
# Opus 5.6 Adversarial Audit Regressions (P0-1, P0-2, P0-3, P1-3):
# Every single non-terminating exploit and u128 undercount MUST be refused!
# ---------------------------------------------------------------------------

# N33 (Opus P0-1a). Conditional `continue` inside loop exit branch (`if`) MUST be refused.
refuse_theorem_with_tactic "opus_p0_1_exit_branch_if_continue_refused" "exit branch can continue the loop" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 100 * n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = 0;
    loop {
        if i < n {
            i = i + 1;
        } else {
            if k == 0 {
                continue;
            }
            break;
        }
    }
    i
}
fn main() -> u8 cost steps { 2000 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3, 0); 0 }
'

# N34 (Opus P0-1b). `match` `continue` inside loop exit branch MUST be refused.
refuse_theorem_with_tactic "opus_p0_1_exit_branch_match_continue_refused" "exit branch can continue the loop" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 100 * n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = 0;
    loop {
        if i < n {
            i = i + 1;
        } else {
            match k {
                0 => { continue; }
                _ => {}
            }
            break;
        }
    }
    i
}
fn main() -> u8 cost steps { 2000 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3, 0); 0 }
'

# N35 (Opus P0-2a). Count-up counter reset in loop header after `let c = i < n` MUST be refused.
refuse_theorem_with_tactic "opus_p0_2_header_reset_up_refused" "without a certified counting header" '
#![bounded]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 100 * n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = 0;
    loop {
        let c = i < n;
        i = 0;
        if c {
            i = i + 1;
        } else {
            break;
        }
    }
    i
}
fn main() -> u8 cost steps { 2000 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3); 0 }
'

# N36 (Opus P0-2b). Countdown counter reset in loop header after `let c = i > 0` MUST be refused.
refuse_theorem_with_tactic "opus_p0_2_header_reset_down_refused" "without a certified counting header" '
#![bounded]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 100 * n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = n;
    loop {
        let c = i > 0;
        i = n;
        if c {
            i = i - 1;
        } else {
            break;
        }
    }
    i
}
fn main() -> u8 cost steps { 2000 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3); 0 }
'

# N37 (Opus P0-3). Inner loop `break` to labeled block skipping outer increment MUST be refused.
refuse_theorem_with_tactic "opus_p0_3_inner_break_labeled_block_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 100 * n + 100 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut i: u64 = 0;
    while i < n {
        '\''b: {
            let mut j: u64 = 0;
            while j < 1 {
                j = j + 1;
                if k == 0 {
                    break '\''b;
                }
            }
            i = i + 1;
        }
    }
    i
}
fn main() -> u8 cost steps { 2000 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3, 0); 0 }
'

# ---------------------------------------------------------------------------
# A labeled block keeps only the facts that all of its exits share. Each loop below runs forever
# when `k` is 0, although the path that reaches the end of the block advances the counter.
# ---------------------------------------------------------------------------

# P24. Every exit advances the counter, so the merged facts still certify the loop.
accept_crate_with_measures "break_block_every_exit_advances" '
from Rattle.app.crate.given use f-given
abbrev pub f {𝓁} : f-given {𝓁, _}
f = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
' '
#![bounded]
#[total]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i + 1; break '\''b; } t = i + 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N44. The early exit leaves `t = i`. Only the other path sets `t = i + 1`.
refuse_theorem_with_tactic "break_block_stale_step_up_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i; break '\''b; } t = i + 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N45. The same, through a block's value.
refuse_theorem_with_tactic "break_block_value_stale_step_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        i = '\''b: { if k == 0 { break '\''b i; } i + 1 };
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N46. The same, counting down.
refuse_theorem_with_tactic "break_block_stale_step_down_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = n;
    while i > 0 {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i; break '\''b; } t = i - 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N47. The same, from a `match` arm.
refuse_theorem_with_tactic "break_block_match_stale_step_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { match k { 0 => { t = i; break '\''b; } _ => {} } t = i + 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N48. The early exit moves the counter back to 0.
refuse_theorem_with_tactic "break_block_reset_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = 0; break '\''b; } t = i + 1; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3, 0); 0 }
'

# N49. A loop that the recognizer accepts still has to be proved to end.
refuse_theorem_with_tactic "loop_without_total_refused" "contains a loop, so it has to be" '
#![bounded]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n { i = i + 1; }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3); 0 }
'

# N50. `total_if` replaces what `#![total]` says, so together they prove too little.
refuse_theorem_with_measures "loop_with_weakened_total_refused" "contains a loop, so it has to be" '
from Rattle.app.crate.given use f-given
abbrev pub f {𝓁} : f-given {𝓁, _}
f = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
' '
#![bounded]
#![total]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
    total_if { ⊥ }
{
    let mut i: u64 = 0;
    while i < n { i = i + 1; }
    i
}
#[partial]
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3); 0 }
'

# N56. So does `panics_only_if`, which lets it panic.
refuse_theorem_with_measures "loop_that_may_panic_refused" "contains a loop, so it has to be" '
from Rattle.app.crate.given use f-given
abbrev pub f {𝓁} : f-given {𝓁, _}
f = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
' '
#![bounded]
#![total]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
    panics_only_if { ⊤ }
{
    let mut i: u64 = 0;
    while i < n { i = i + 1; }
    i
}
#[partial]
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3); 0 }
'

# N51. AnTT refuses a measure that doesn't fall.
refuse_theorem_with_measures "loop_with_constant_measure_refused" "loop-i-smaller" '
from Rattle.app.crate.given use f-given
abbrev pub f {𝓁} : f-given {𝓁, _}
f = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n; }
' '
#![bounded]
#[total]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 200 * n + 200 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n { i = i + 1; }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 } { let _ = f(3); 0 }
'

# P25. Exits that all advance the counter, in ways that the merged facts have to keep: two breaks
# with no fallthrough, strides and conditions set on each path, unequal advances, and `k + i`.
accept_crate_with_measures "merged_exit_facts_keep_sound_loops" '
from RattleGenerated.Prelude use ◌+◌
from Rattle.app.crate.given use both_break-given, counter_on_the_right-given, either_stride-given, kept_condition-given, unequal_advances-given
abbrev pub both_break {𝓁} : both_break-given {𝓁, _}
both_break = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
abbrev pub either_stride {𝓁} : either_stride-given {𝓁, _}
either_stride = record { loop-i = λ now. now.i ≤ now.n + 1; loop-i-measure = λ now. now.n - now.i; }
abbrev pub kept_condition {𝓁} : kept_condition-given {𝓁, _}
kept_condition = record { loop-i = λ now. now.i ≤ now.n + now.k; loop-i-measure = λ now. now.n - now.i; }
abbrev pub unequal_advances {𝓁} : unequal_advances-given {𝓁, _}
unequal_advances = record { loop-i = λ now. now.i ≤ now.n + 1; loop-i-measure = λ now. now.n - now.i; }
abbrev pub counter_on_the_right {𝓁} : counter_on_the_right-given {𝓁, _}
counter_on_the_right = record { loop-i = λ now. now.i ≤ now.n + now.k + 1; loop-i-measure = λ now. now.n - now.i; }
' '
#![bounded]
#[total]
fn both_break(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i + 1; break '\''b; } t = i + 1; break '\''b; }
        i = t;
    }
    i
}

#[total]
fn either_stride(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut d: u64 = 0;
        '\''b: { if k == 0 { d = 1; break '\''b; } d = 2; }
        i = i + d;
    }
    i
}

#[total]
fn kept_condition(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut ok = false;
        '\''b: { if n == 3 { ok = k != 0; break '\''b; } ok = k != 0; }
        if !ok { return i; }
        i = i + k;
    }
    i
}

#[total]
fn unequal_advances(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i + 2; break '\''b; } t = i + 1; }
        i = t;
    }
    i
}

#[total]
fn counter_on_the_right(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 1;
    while i < n {
        if i == 0 { return i; }
        '\''b: { if n == 2 { break '\''b; } }
        if k == 0 { return i; }
        i = k + i;
    }
    i
}

fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 4096 } {
    let _ = both_break(3, 0);
    let _ = either_stride(3, 0);
    let _ = kept_condition(3, 1);
    let _ = unequal_advances(3, 1);
    let _ = counter_on_the_right(3, 1);
    0
}
'

# N52. Two breaks and no fallthrough. The last one advances, and the first doesn't.
refuse_theorem_with_tactic "two_breaks_one_stale_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t: u64 = 0;
        '\''b: { if k == 0 { t = i; break '\''b; } t = i + 1; break '\''b; }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 }
{ if f(3, 0) == 3 { 0 } else { 1 } }
'

# N53. An inner loop resets the temporary before it leaves the block.
refuse_theorem_with_tactic "inner_loop_resets_step_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut t = i + 1;
        '\''b: {
            let mut j: u64 = 0;
            while j < 1 { if k == 0 { t = i; break '\''b; } j = j + 1; }
            t = i + 1;
        }
        i = t;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 }
{ if f(3, 0) == 3 { 0 } else { 1 } }
'

# N54. One exit makes the stride 0.
refuse_theorem_with_tactic "exit_with_zero_stride_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut d: u64 = 1;
        '\''b: { if k == 0 { d = 0; break '\''b; } d = 1; }
        i = i + d;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 }
{ if f(3, 0) == 3 { 0 } else { 1 } }
'

# N55. One exit sets the flag without testing the stride.
refuse_theorem_with_tactic "exit_with_stale_condition_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, k: u64) -> u64
    requires { n < 1000 × k < 1000 }
    cost steps { 200 * n + 200 } cost mem_bytes { 0 } cost space { 512 }
{
    let mut i: u64 = 0;
    while i < n {
        let mut ok = k != 0;
        '\''b: { if n == 3 { ok = true; break '\''b; } ok = k != 0; }
        if !ok { return i; }
        i = i + k;
    }
    i
}
fn main() -> u8 cost steps { 200000 } cost mem_bytes { 0 } cost space { 2048 }
{ if f(3, 0) == 3 { 0 } else { 1 } }
'

# N38 (Opus P1-3a). `u128::to_le_bytes` MUST be refused (not in audited <= 64-bit leaf table).
cat > "$work/u128_bytes.rt" <<'END'
#![bounded]
fn f(x: u128) -> [u8; 16]
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 128 }
{
    x.to_le_bytes()
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(1); 0 }
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/u128_bytes.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/u128_bytes.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/u128_bytes.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/u128_bytes.c" \
  --antt "Lib.antt=$work/core_proofs.antt" "$work/u128_bytes.rt" || \
  ! grep -qF -- "which has no \`cost\` clause" "$work/errors"; then
  echo "FAIL bounded negative (opus_p1_3_u128_to_le_bytes_refused): expected refusal"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): opus_p1_3_u128_to_le_bytes_refused"

# N39 (Opus P1-3b). `u128::saturating_add` MUST be refused (not in audited <= 64-bit leaf table).
cat > "$work/u128_sat.rt" <<'END'
#![bounded]
fn f(a: u128, b: u128) -> u128
    cost steps { 32 }
    cost mem_bytes { 0 }
    cost space { 64 }
{
    a.saturating_add(b)
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(1, 2); 0 }
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/u128_sat.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/u128_sat.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/u128_sat.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/u128_sat.c" \
  --antt "Lib.antt=$work/core_proofs.antt" "$work/u128_sat.rt" || \
  ! grep -qF -- "which has no \`cost\` clause" "$work/errors"; then
  echo "FAIL bounded negative (opus_p1_3_u128_saturating_add_refused): expected refusal"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): opus_p1_3_u128_saturating_add_refused"

# P23. Path-sensitive guarded variable-stride loops, `&mut [T].len()` reborrow loop bounds,
#      and slice-param copy propagation into parametric bounded callees!
write_invariants '
from RattleGenerated.Prelude use length
from Rattle.app.crate.given use sum_slice-given, var_stride_ret-given, var_stride_widen-given, zero_mut_slice-given
abbrev pub var_stride_ret {𝓁} : var_stride_ret-given {𝓁, _}
var_stride_ret = record { loop-pos = λ now. now.pos ≤ now.n + now.step; loop-pos-measure = λ now. now.n - now.pos; }
abbrev pub var_stride_widen {𝓁} : var_stride_widen-given {𝓁, _}
var_stride_widen = record { loop-pos = λ now. now.pos ≤ now.n + 255; loop-pos-measure = λ now. now.n - now.pos; }
abbrev pub zero_mut_slice {𝓁} : zero_mut_slice-given {𝓁, _}
zero_mut_slice = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
abbrev pub sum_slice {𝓁} : sum_slice-given {𝓁, _}
sum_slice = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
'
sed -i 's/, ◌-◌, ◌≤◌/, ◌+◌, ◌-◌, ◌≤◌/' "$work/Invariants.antt"
install -m 644 "$work/Invariants.antt" "$work/stride_invariants.antt"

cat > "$work/var_stride_mut_slice.rt" <<'END'
#![bounded]

#[total]
fn var_stride_ret(n: u64, step: u64) -> u64
    requires { n < 1000 × step < 100 }
    cost steps { 32 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut pos: u64 = 0;
    while pos < n {
        if step == 0 {
            return pos;
        }
        pos = pos + step;
    }
    pos
}

#[total]
fn var_stride_widen(n: usize, step8: u8) -> usize
    requires { n < 1000 }
    cost steps { 32 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut pos: usize = 0;
    while pos < n {
        if step8 >= 1 {
            let s: usize = step8 as usize;
            pos = pos + s;
        } else {
            break;
        }
    }
    pos
}

#[total]
fn zero_mut_slice(out: &mut [u8]) -> usize
    requires { length out.old < 10000 }
    cost steps { 32 * (length out.old) + 64 }
    cost mem_bytes { length out.old }
    cost space { 256 }
{
    let n = out.len();
    let mut i: usize = 0;
    while i < n {
        out[i] = 0;
        i = i + 1;
    }
    n
}

#[total]
fn sum_slice(data: &[u8]) -> u64
    requires { length data.now < 10000 }
    cost steps { 32 * (length data.now) + 64 }
    cost mem_bytes { length data.now }
    cost space { 256 }
{
    let n = data.len();
    let mut acc: u64 = 0;
    let mut i: usize = 0;
    while i < n {
        acc = acc ^ (data[i] as u64);
        i = i + 1;
    }
    acc
}

fn sum_slice_copy(data: &[u8]) -> u64
    requires { length data.now < 10000 }
    cost steps { 32 * (length data.now) + 128 }
    cost mem_bytes { length data.now }
    cost space { 512 }
{
    let alias: &[u8] = data;
    sum_slice(alias)
}

fn main() -> u8
    cost steps { 400 }
    cost mem_bytes { 0 }
    cost space { 512 }
{
    let _ = var_stride_ret(5, 2);
    let _ = var_stride_widen(5, 2);
    0
}
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/vsm.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/var_stride_mut_slice.rt"
"$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/vsm.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/vsm.c" \
  --antt "Invariants.antt=$work/stride_invariants.antt" --antt "Lib.antt=$work/core_proofs.antt" "$work/var_stride_mut_slice.rt"
echo "PASS bounded positive (P23): guarded variable-stride, &mut [u8].len(), and slice-copy callee propagation"

# N40. Unguarded variable-stride (`step` could be 0) MUST be refused!
refuse_theorem_with_tactic "unguarded_var_stride_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64, step: u64) -> u64
    requires { n < 1000 × step < 100 }
    cost steps { 32 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut pos: u64 = 0;
    while pos < n {
        pos = pos + step;
    }
    pos
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3, 1); 0 }
'

# N41. Wrapping variable-stride (`wrapping_add(step)` could wrap past `n`) MUST be refused!
cat > "$work/wrapping_var_stride.rt" <<'END'
#![bounded]
fn f(n: u64, step: u64) -> u64
    requires { n < 1000 }
    cost steps { 32 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut pos: u64 = 0;
    while pos < n {
        if step == 0 {
            return pos;
        }
        pos = pos.wrapping_add(step);
    }
    pos
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3, 1); 0 }
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/wvs.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/wrapping_var_stride.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/wvs.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/wvs.c" \
  --antt "Lib.antt=$work/core_proofs.antt" "$work/wrapping_var_stride.rt" || \
  ! grep -qF -- "does not strictly advance its counter on every path" "$work/errors"; then
  echo "FAIL bounded negative (wrapping_var_stride_refused): expected refusal"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): wrapping_var_stride_refused"

# N42. Sneaky zero-stride stall branch (`if k > 0 { k -= 1 } else { pos += 1 }`) MUST be refused!
refuse_theorem_with_tactic "sneaky_stall_branch_refused" "does not strictly advance its counter on every path" '
#![bounded]
fn f(n: u64) -> u64
    requires { n < 1000 }
    cost steps { 32 * n + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let mut pos: u64 = 0;
    let mut k: u64 = 10000;
    while pos < n {
        if k > 0 {
            k = k - 1;
        } else {
            pos = pos + 1;
        }
    }
    pos
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { let _ = f(3); 0 }
'

# N43. Lying `cost mem_bytes { 0 }` on `&mut [u8].len()` loop MUST be refused!
write_invariants '
from Rattle.app.crate.given use zero_mut_bad-given
abbrev pub zero_mut_bad {𝓁} : zero_mut_bad-given {𝓁, _}
zero_mut_bad = record { loop-i = λ now. now.i ≤ now.n; loop-i-measure = λ now. now.n - now.i; }
'
install -m 644 "$work/Invariants.antt" "$work/mut_invariants.antt"

cat > "$work/mut_slice_bad_mem.rt" <<'END'
#![bounded]
#[total]
fn zero_mut_bad(out: &mut [u8]) -> usize
    requires { length out.old < 10000 }
    cost steps { 32 * (length out.old) + 32 }
    cost mem_bytes { 0 }
    cost space { 256 }
{
    let n = out.len();
    let mut i: usize = 0;
    while i < n {
        out[i] = 0;
        i = i + 1;
    }
    n
}
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { 0 }
END
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/msbm.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/mut_slice_bad_mem.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/msbm.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/msbm.c" \
  --antt "Invariants.antt=$work/mut_invariants.antt" --antt "Lib.antt=$work/core_proofs.antt" "$work/mut_slice_bad_mem.rt" || \
  ! grep -qF -- "cost bound violated for \`app::zero_mut_bad\` (\`cost mem_bytes\`)" "$work/errors"; then
  echo "FAIL bounded negative (mut_slice_bad_mem): expected refusal"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): mut_slice_bad_mem_refused"

# The fixed charges are compared with the bodies in a crate that is named `core`, so these are small ones.
# `slice::element` is charged 8 steps.
krate=core
core_theorem() {
  "$RATTLE" contracts --crate-name $krate --library-crates $krate --threads 8 --output "$work/small_core.c" \
    "${libraries[@]}" --logic-hashes "$hashes" --untracked "$work/small_core.rt"
  status=0
  "$RATTLE" theorem --crate-name $krate --library-crates $krate --threads 8 --output "$work/small_core.t" \
    "${libraries[@]}" --logic-hashes "$hashes" --untracked --contracts "$work/small_core.c" "$@" \
    "$work/small_core.rt" 2> "$work/errors" || status=$?
}

small_core() {
  cat > "$work/small_core.rt" <<END
#![targets("x86_64-linux")]
#![total]
pub mod slice {
$1
}
pub fn pay(x: u32) -> u32 cost steps { 10 } { slice::element(x) }
END
}

refuse_small_core() {
  local label="$1"
  local expected="$2"
  core_theorem "${@:3}"
  if [[ $status != 1 ]] || ! grep -qF -- "$expected" "$work/errors"; then
    echo "FAIL bounded negative ($label): expected a refusal with: $expected"
    cat "$work/errors" || true
    exit 1
  fi
  echo "PASS bounded negative (core charge): $label"
}
ten_steps='let a = x ^ 1; let b = a ^ 2; let c = b ^ 3; let d = c ^ 4; let e = d ^ 5;
        let f = e ^ 6; let g = f ^ 7; let h = g ^ 8; let i = h ^ 9; i ^ 10'

# P26. A body that costs no more than its charge.
small_core '    pub fn element(x: u32) -> u32 { x ^ 1 }'
core_theorem
if [[ $status != 0 ]]; then
  echo "FAIL bounded positive (core_charge_that_holds)"
  cat "$work/errors"
  exit 1
fi
echo "PASS bounded positive: core_charge_that_holds"

# N58. A body that costs more. N59. The same when `--only` picks just its caller.
small_core "    pub fn element(x: u32) -> u32 { $ten_steps }"
too_low='`core::slice::element` costs 11 steps, 0 mem_bytes'
refuse_small_core "core_charge_too_low" "$too_low"
refuse_small_core "core_charge_too_low_with_only" "$too_low" --only pay

# N60. A function that is named like the one that ends a panic, and that returns, isn't free.
small_core "    pub fn element(x: u32) -> u32 { out_of_bounds(x) }
    pub fn out_of_bounds(x: u32) -> u32 { $ten_steps }"
refuse_small_core "core_out_of_bounds_that_returns" \
  'calls unbounded function `core::slice::out_of_bounds`, which has no `cost` clause'

# N61. A charged function that may run forever, here through the function that ends a panic. N62. The same, where
# that one calls itself. N63. It is generic and marked total, which only assumes that its bounds' methods end.
# N64. The same with no parameter. N65. One that is marked total can't hide it, since AnTT asks for the proof.
endless_core() {
  cat > "$work/small_core.rt" <<END
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
pub mod slice {
    pub trait Spin { fn spin() -> !; }
    impl Spin for u32 { fn spin() -> ! { loop {} } }
    $1
    pub fn element(x: u32) -> u32 $2 { if x == 0 { $3 } else { x } }
    $4
}
#[bounded]
pub fn pay(x: u32) -> u32 cost steps { 10 } { slice::element(x) }
END
}
unproved='`core::slice::element` has a leaf charge, and nothing proves that it ends'
endless_core '' '' 'out_of_bounds()' 'pub fn out_of_bounds() -> ! { loop {} }'
refuse_small_core "core_charge_of_an_endless_loop" "$unproved"
endless_core '' '' 'out_of_bounds()' 'pub fn out_of_bounds() -> ! { out_of_bounds() }'
refuse_small_core "core_charge_of_endless_recursion" "$unproved"
endless_core '' '' 'out_of_bounds::<u32>()' '#[total] pub fn out_of_bounds<T: Spin>() -> ! { T::spin() }'
refuse_small_core "core_charge_behind_a_generic" "$unproved"
where_clause='#[total] pub fn out_of_bounds() -> ! where u32: Spin { u32::spin() }'
endless_core '' '' 'out_of_bounds()' "$where_clause"
refuse_small_core "core_charge_behind_a_where_clause" "$unproved"
cat > "$work/small_core.rt" <<END
#![total]
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
pub mod slice {
    pub trait Spin { fn spin() -> !; }
    impl Spin for u32 { #[partial] fn spin() -> ! { loop {} } }
    pub fn element(x: u32) -> u32 panics_only_if { ⊤ } { if x == 0 { out_of_bounds() } else { x } }
    pub fn out_of_bounds() -> ! where u32: Spin panics_only_if { ⊤ } { u32::spin() }
}
END
refuse_small_core "core_charge_of_a_total_function_that_may_not_end" 'goal out_of_bounds-ends'

# N66. A bound on the charged function itself. Its proof would only assume that the bound's methods end.
cat > "$work/small_core.rt" <<END
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
pub mod slice {
    pub trait Spin { fn spin() -> !; }
    impl Spin for u32 { fn spin() -> ! { loop {} } }
    #[total] pub fn element(x: u32) -> u32 where u32: Spin { if x == 0 { out_of_bounds() } else { x } }
    #[total] pub fn out_of_bounds() -> ! where u32: Spin { u32::spin() }
}
#[bounded]
pub fn pay(x: u32) -> u32 cost steps { 10 } { slice::element(x) }
END
refuse_small_core "core_charge_of_a_function_with_a_bound" "$unproved"

# N67. Another library's function that is marked as one of `core`'s has no charge.
cat > "$work/small_core.rt" <<END
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
#[lang = "non_null"] pub struct NonNull<T>;
#[lang = "mut_slice"] pub struct MutSlice<'a, T> { start: NonNull<T>, len: usize }
#[lang = "checked_index_mut"]
pub fn idx<'a, T>(slice: &'a mut [T], index: usize) -> &'a mut T { loop {} }
#[bounded]
pub fn pay<'a>(slice: &'a mut [u8]) -> &'a mut u8 cost steps { 200 } { idx(slice, 0) }
END
krate=alloc
refuse_small_core "charge_by_another_librarys_lang_item" 'function `alloc::idx`, which has no `cost` clause'
krate=core

# N68. `core`'s slices are taken to have 16 bytes, so an alignment that makes them larger is refused.
cat > "$work/small_core.rt" <<END
#[lang = "prelude"] pub mod prelude {}
#[lang = "drop"] pub trait Drop { fn drop(&mut self); }
#[lang = "non_null"] pub struct NonNull<T>;
#[repr(align(1024))]
#[lang = "mut_slice"] pub struct MutSlice<'a, T> { start: NonNull<T>, len: usize }
pub mod slice { #[total] pub fn element(x: u32) -> u32 { x } }
#[bounded]
pub fn pay<'a>(s: MutSlice<'a, u8>) -> MutSlice<'a, u8> cost steps { 128 } cost space { 128 } { s }
END
refuse_small_core "core_slice_with_a_larger_alignment" '`core::MutSlice` is aligned more than cost limits assume'

# P45 + N69. The rules for costs recurse into nested statements, so a function may nest its MIR's only 32 deep. That
# is a limit of the compiler, and nothing is wrong with a function that nests them deeper.
nested_ifs() {
  local inner=0 level
  for ((level = $1; level > 0; level--)); do inner="if x > $level { $inner } else { $level }"; done
  printf '%s\n' "#[bounded] #[total] fn deep(x: u32) -> u32 cost steps { 5000 } cost mem_bytes { 0 } cost space { 20000 } { $inner }" \
    '#[bounded] fn main() -> u8 cost steps { 6000 } cost mem_bytes { 0 } cost space { 30000 } { let _ = deep(3); 0 }'
}
accept_crate "ifs_that_nest_32_deep" "$(nested_ifs 32)"
refuse_theorem "ifs_that_nest_33_deep" '`app::deep` has statements that nest more than 32 levels deep' "$(nested_ifs 33)"

# Charge a read for the representation of Option, including the tag and
# padding. Even for a reference the model budgets a separate tag, though
# the backend can use a spare representation of the reference instead.
option_inputs=("${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic"
  --untracked --interface "$work/core.interface" --contracts "$work/core.contracts")

# shellcheck source=rattle/tests/prover/bounded-layouts.sh
source "$(dirname "$0")/bounded-layouts.sh"
layout_inputs "$work"
for depth in 16 128; do
  step contracts deep "${option_inputs[@]}" --max-type-depth "$depth" "$work/deep.rt"
  step theorem deep "${option_inputs[@]}" --max-type-depth "$depth" --contracts "$work/deep.contracts" \
    --antt "Lib.antt=$work/core_proofs.antt" "$work/deep.rt"
done
echo 'PASS bounded positive: indexed references with two different type-depth limits'

step interface base --interface "$work/core.interface" "$work/base.rt"
step contracts base "${option_inputs[@]}" "$work/base.rt"
step interface other --interface "$work/core.interface" --interface "$work/base.interface" "$work/other.rt"
base_inputs=("${option_inputs[@]}" --interface "$work/base.interface" --contracts "$work/base.contracts")
step contracts other "${base_inputs[@]}" "$work/other.rt"
address_inputs=("${base_inputs[@]}" --interface "$work/other.interface" --contracts "$work/other.contracts")
step contracts addresses "${address_inputs[@]}" "$work/addresses.rt"
step theorem addresses "${address_inputs[@]}" --contracts "$work/addresses.contracts" \
  --antt "Lib.antt=$work/core_proofs.antt" "$work/addresses.rt"
echo 'PASS bounded positive: indexed references to foreign, local, generic, enum and Option elements'
option_contracts() {
  step contracts app "${option_inputs[@]}" "$work/option.rt"
}
option_theorem() {
  step theorem app "${option_inputs[@]}" --contracts "$work/app.contracts" "$work/option.rt"
}
# Only the type definitions mention these imports. No function names
# Option or the inner tuple directly.
cat > "$work/option.rt" <<'END'
#![bounded]
struct Wrapper { tag: Option<u8>, value: ((u8, u8), u64) }
fn pass(x: Wrapper) -> Wrapper
    cost steps { 128 } cost mem_bytes { 0 } cost space { 256 }
{ x }
END
option_contracts
option_theorem
echo 'PASS bounded positive: imported layouts through a local type'

cat > "$work/option.rt" <<'END'
#![bounded]
#[total]
pub fn pair(x: &Option<(u8, usize)>) -> Option<(u8, usize)>
    cost steps { 256 } cost mem_bytes { 24 } cost space { 512 }
{ *x }
#[total]
pub fn byte(x: &Option<u8>) -> Option<u8>
    cost steps { 256 } cost mem_bytes { 2 } cost space { 512 }
{ *x }
#[total]
pub fn wide(x: &Option<u128>) -> Option<u128>
    cost steps { 256 } cost mem_bytes { 32 } cost space { 512 }
{ *x }
#[total]
pub fn borrow<'a>(x: &Option<&'a u8>) -> Option<&'a u8>
    cost steps { 256 } cost mem_bytes { 16 } cost space { 512 }
{ *x }
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { 0 }
END
option_contracts
option_theorem
echo 'PASS bounded positive: reading core Option at the declared byte limits'

sed -i 's/mem_bytes { 24 }/mem_bytes { 23 }/; s/mem_bytes { 2 }/mem_bytes { 1 }/
        s/mem_bytes { 32 }/mem_bytes { 31 }/; s/mem_bytes { 16 }/mem_bytes { 15 }/' "$work/option.rt"
option_contracts
if ! fails option_theorem; then
  echo 'FAIL: reading an Option with one byte too little'
  cat "$work/errors"
  exit 1
fi
for name in pair byte wide borrow; do
  if ! grep -qF "cost bound violated for \`app::$name\` (\`cost mem_bytes\`)" "$work/errors"; then
    echo "FAIL: no refusal of the read in $name"
    cat "$work/errors"
    exit 1
  fi
done
echo 'PASS bounded negative: all four reads need the last byte'

# A user type with the same name has its own layout. Its two-field
# variant cannot fit in the budget of core's Option<u8>.
cat > "$work/option.rt" <<'END'
#![bounded]
enum Option<T> {
    Absent,
    Present(T, u128),
}
#[total]
fn keep(x: Option<u8>) -> Option<u8>
    cost steps { 128 } cost mem_bytes { 0 } cost space { 2 }
{ x }
fn main() -> u8 cost steps { 200 } cost mem_bytes { 0 } cost space { 512 } { 0 }
END
option_contracts
if ! fails option_theorem || ! grep -qF 'cost bound violated for `app::keep` (`cost space`)' "$work/errors"; then
  echo 'FAIL: the private Option has a second field'
  cat "$work/errors"
  exit 1
fi

# Both forms still need the library's Drop impl. It has no cost clause.
for drop_price in '' 'cost steps { 1000 } cost mem_bytes { 32 } cost space { 256 }'; do
  cat > "$work/option.rt" <<END
struct Guard { field: u8 }
impl Drop for Guard {
    #[total]
    fn drop(&mut self) $drop_price { self.field = 0; }
}
#[bounded]
#[total]
fn discard(x: Option<Guard>)
    cost steps { 100 } cost mem_bytes { 100 } cost space { 256 }
{}
fn main() -> u8 { 0 }
END
  option_contracts
  if ! fails option_theorem || ! grep -qF 'calls unbounded function `core::option::Option::impl-Drop::drop`' "$work/errors"; then
    echo 'FAIL: the call to Option::drop needs a bound'
    cat "$work/errors"
    exit 1
  fi
done
# An allocator or another library can name a fetch directly. The cost
# checker has to handle it even if a separate proof by hand is still due.
fetch_case() {
  cat > "$work/small_core.rt" <<END
#[lang = "prelude"]
pub mod prelude {}
#[intrinsic = "$1"]
unsafe fn fetch<T>(target: *mut T, operand: T) -> T;

#[bounded]
#[total]
pub fn update(x: &mut u32, y: u32) -> u32
    cost steps { 64 }
    cost mem_bytes { $2 }
    cost space { 512 }
{
    unsafe { fetch(&raw mut *x, y) }
}
END
}
for suffix in '' _seq_cst; do
  for op in fetch_and fetch_or fetch_xor; do
    fetch_case "$op$suffix" 8
    refuse_small_core "$op$suffix" 'A bitwise fetch can retry'
  done
  # Addition reaches the ordinary read and write charge for a u32.
  fetch_case "fetch_add$suffix" 7
  refuse_small_core "fetch_add${suffix}_short" 'computed MIR mem_bytes: 8'
  fetch_case "fetch_add$suffix" 8
  refuse_small_core "fetch_add${suffix}_by_hand" 'update-by_hand'
  if grep -Eq 'cost bound violated|atomic fetch without a fixed cost' "$work/errors"; then
    cat "$work/errors"
    exit 1
  fi
done
echo "ALL BOUNDED & COST FRONTEND POSITIVE AND NEGATIVE CONTROLS PASSED!"
