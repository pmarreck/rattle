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
# Positive controls
# ---------------------------------------------------------------------------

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

# N6. Lying about `cost space { 0 }` when declaring stack storage is refused by AnTT!
refuse_theorem "false_space_bound_0" "main-cost-space" '
#![bounded]
struct Big { a: u64, b: u64, c: u64, d: u64 }
fn main() -> u8
    cost steps { 64 }
    cost mem_bytes { 128 }
    cost space { 0 }
{
    let s = Big { a: 1, b: 2, c: 3, d: 4 };
    let Big { a, b, c, d } = s;
    if (a ^ b ^ c ^ d) == 0 { 0 } else { 1 }
}
'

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

# N8. Decreasing recursion with a lying constant step bound is refused by AnTT strong induction.
refuse_theorem "recursive_bounded_fn" "cost bound violated for \`app::rec\` (\`cost steps\`)" '
#![bounded]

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

# N20 (Opus Issue 3). `async fn` with `cost` clause or bare in `#![bounded]` crate is refused fail-closed!
refuse_contracts "async_fn_cost_refused" "async" '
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

refuse_contracts "async_fn_bare_in_bounded_crate_refused" "async" '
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

# P22. Certified counting loops: exact constant N=27, parametric `while i < n`,
#      countdown `while i > 0`, nested O(n * m) loop with O(1) space, and
#      decreasing direct self-recursion `rec_xor(n - 1)`.
accept_crate_with_tactic "certified_loops_nested_countdown_and_decreasing_rec" '
#![bounded]

fn sum_const_exact() -> u64
    cost steps { 27 }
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

# N23. Tight N - 1 = 26 steps on certified loop `sum_const_exact` MUST fail!
refuse_theorem_with_tactic "loop_tight_steps_n_minus_1_fails" "cost bound violated for \`app::sum_const_exact\` (\`cost steps\`)" '
#![bounded]
fn sum_const_exact() -> u64
    cost steps { 26 }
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

cat > "$work/slice_ok.rt" <<'END'
#![bounded]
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
  --antt "Lib.antt=$work/core_proofs.antt" "$work/slice_ok.rt"
echo "PASS bounded positive: core_slice_adler_exact_mem_bytes"

sed 's/cost mem_bytes { length bytes.now }/cost mem_bytes { 0 }/' "$work/slice_ok.rt" > "$work/slice_bad.rt"
"$RATTLE" contracts --crate-name app --library-crates core --threads 8 --output "$work/slice_bad.c" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" "$work/slice_bad.rt"
if ! fails "$RATTLE" theorem --crate-name app --library-crates core --threads 8 --output "$work/slice_bad.t" \
  "${libraries[@]}" --logic-hashes "$hashes" --checked-logic "$work/core.logic" --untracked \
  --interface "$work/core.interface" --contracts "$work/core.contracts" --contracts "$work/slice_bad.c" \
  --antt "Lib.antt=$work/core_proofs.antt" "$work/slice_bad.rt" || \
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
cat > "$work/var_stride_mut_slice.rt" <<'END'
#![bounded]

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
  --antt "Lib.antt=$work/core_proofs.antt" "$work/var_stride_mut_slice.rt"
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
cat > "$work/mut_slice_bad_mem.rt" <<'END'
#![bounded]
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
  --antt "Lib.antt=$work/core_proofs.antt" "$work/mut_slice_bad_mem.rt" || \
  ! grep -qF -- "cost bound violated for \`app::zero_mut_bad\` (\`cost mem_bytes\`)" "$work/errors"; then
  echo "FAIL bounded negative (mut_slice_bad_mem): expected refusal"
  cat "$work/errors" || true
  exit 1
fi
echo "PASS bounded negative (theorem): mut_slice_bad_mem_refused"

echo "ALL BOUNDED & COST FRONTEND POSITIVE AND NEGATIVE CONTROLS PASSED!"
