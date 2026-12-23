#!/usr/bin/env bash
# Mechanically verifies P0-1:
#   1. Every `.inst 0x...` word in `lab/backend/arm64/inst.rt` matches the exact decimal
#      encoding in `encode_ext_word` in `lab/backend/arm64/proofs/src/Simd.antt`.
#   2. Every `encode_ext_word` decimal constant in `Simd.antt` disassembles cleanly via
#      `llvm-mc -triple=aarch64-apple-darwin -mattr=+sme2,+lse,+sha2` to the exact expected
#      opcode, registers, addressing mode, and immediates.
#   3. Four negative controls substitute VALID 32-bit encodings (wrong register, wrong
#      addressing mode, wrong operation, and emitter-only drift) and verify each fails.
set -euo pipefail

SIMD_ANTT="${1:-lab/backend/arm64/proofs/src/Simd.antt}"
INST_RT="${2:-lab/backend/arm64/inst.rt}"

verify_once() {
  local simd_file=$1 inst_file=$2
  local errors=0

  # Canonical expected disassembly (whitespace-normalized) for every A64ExtWord.
  declare -A EXPECTED=(
    [ew_stp_d8_d9]="stp d8, d9, [sp, #-64]!"
    [ew_stp_d10_d11]="stp d10, d11, [sp, #16]"
    [ew_stp_d12_d13]="stp d12, d13, [sp, #32]"
    [ew_stp_d14_d15]="stp d14, d15, [sp, #48]"
    [ew_ldp_d14_d15]="ldp d14, d15, [sp, #48]"
    [ew_ldp_d12_d13]="ldp d12, d13, [sp, #32]"
    [ew_ldp_d10_d11]="ldp d10, d11, [sp, #16]"
    [ew_ldp_d8_d9]="ldp d8, d9, [sp], #64"
    [ew_smstart_sm]="smstart sm"
    [ew_smstop_sm]="smstop sm"
    [ew_rdsvl_x11]="rdsvl x11, #1"
    [ew_dup_z1_w7]="mov z1.b, w7"
    [ew_whilelo_b]="whilelo p0.b, x10, x8"
    [ew_ld1b_z0]="ld1b { z0.b }, p0/z, [x9, x10]"
    [ew_eor_z0_z1]="eor z0.d, z0.d, z1.d"
    [ew_and_z0_z1]="and z0.d, z0.d, z1.d"
    [ew_orr_z0_z1]="orr z0.d, z0.d, z1.d"
    [ew_add_z0_z1]="add z0.b, z0.b, z1.b"
    [ew_st1b_z0]="st1b { z0.b }, p0, [x9, x10]"
    [ew_st1b_z1]="st1b { z1.b }, p0, [x9, x10]"
    [ew_dup_v1_w7]="dup v1.16b, w7"
    [ew_ldr_q0]="ldr q0, [x9, x10]"
    [ew_eor_v0_v1]="eor v0.16b, v0.16b, v1.16b"
    [ew_and_v0_v1]="and v0.16b, v0.16b, v1.16b"
    [ew_orr_v0_v1]="orr v0.16b, v0.16b, v1.16b"
    [ew_add_v0_v1]="add v0.16b, v0.16b, v1.16b"
    [ew_str_q0]="str q0, [x9, x10]"
    [ew_str_q1]="str q1, [x9, x10]"
    [ew_ldaddal_x]="ldaddal x1, x0, [x0]"
    [ew_sha256h]="sha256h q0, q1, v2.4s"
    [ew_sha256su0]="sha256su0 v2.4s, v3.4s"
  )

  # Map emitter `.inst 0x...` words extracted in order from `inst.rt`.
  local -A EMITTER_HEX=()
  local inst_words
  inst_words=$(grep -oE '\.inst 0x[0-9a-fA-F]{8}' "$inst_file" | awk '{print tolower($2)}')
  local w
  for w in $inst_words; do
    EMITTER_HEX["$w"]=1
  done

  local -A PROOF_HEX=()
  local count=0
  while read -r name dec comment_hex; do
    [[ -n "$name" ]] || continue
    count=$((count + 1))
    local actual_hex
    actual_hex=$(printf "0x%08x" "$dec")
    if [[ "$actual_hex" != "${comment_hex,,}" ]]; then
      echo "FAIL: $name decimal $dec ($actual_hex) != comment $comment_hex" >&2
      errors=$((errors + 1))
    fi
    PROOF_HEX["$actual_hex"]="$name"

    local b0="0x${actual_hex:8:2}" b1="0x${actual_hex:6:2}" b2="0x${actual_hex:4:2}" b3="0x${actual_hex:2:2}"
    local raw_dis norm_dis
    if ! raw_dis=$(printf "%s %s %s %s\n" "$b0" "$b1" "$b2" "$b3" | llvm-mc --disassemble -triple=aarch64-apple-darwin -mattr=+sme2,+lse,+sha2 2>&1); then
      echo "FAIL: llvm-mc rejected $name ($actual_hex): $raw_dis" >&2
      errors=$((errors + 1))
      continue
    fi
    if grep -q 'warning:' <<<"$raw_dis"; then
      echo "FAIL: llvm-mc warning on $name ($actual_hex): $raw_dis" >&2
      errors=$((errors + 1))
      continue
    fi
    norm_dis=$(grep -vE '^\s*\.text\s*$' <<<"$raw_dis" | tr '\t' ' ' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/ /g')
    local want="${EXPECTED[$name]:-}"
    if [[ -z "$want" ]]; then
      echo "FAIL: unexpected A64ExtWord $name not in semantic table" >&2
      errors=$((errors + 1))
    elif [[ "$norm_dis" != "$want" ]]; then
      echo "FAIL: semantic mismatch for $name ($actual_hex): got '$norm_dis', expected '$want'" >&2
      errors=$((errors + 1))
    fi
  done < <(awk '/^encode_ext_word / { print $2, $4, $6 }' "$simd_file")

  if [[ "$count" != 31 ]]; then
    echo "FAIL: expected 31 encode_ext_word entries, found $count" >&2
    errors=$((errors + 1))
  fi

  # Every `.inst 0x...` emitted by `inst.rt` must appear in `encode_ext_word`.
  local emitter_count=0
  for w in "${!EMITTER_HEX[@]}"; do
    emitter_count=$((emitter_count + 1))
    if [[ -z "${PROOF_HEX[$w]:-}" ]]; then
      echo "FAIL: emitter word $w in $inst_file has no matching encode_ext_word in $simd_file" >&2
      errors=$((errors + 1))
    fi
  done
  if [[ "$emitter_count" != 28 ]]; then
    echo "FAIL: expected 28 unique .inst words in $inst_file, found $emitter_count" >&2
    errors=$((errors + 1))
  fi

  return "$errors"
}

verify_once "$SIMD_ANTT" "$INST_RT"
echo "Verified all 31 A64ExtWord encodings via llvm-mc disassembly and 28/28 inst.rt bijective correspondence"

# Negative controls: valid, representable 32-bit encodings with semantic errors MUST fail!
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

check_mut() {
  local label=$1 target=$2 sed_expr=$3
  install -m 644 "$SIMD_ANTT" "$work/Simd.antt"
  install -m 644 "$INST_RT" "$work/inst.rt"
  if [[ "$target" == "simd" ]]; then
    sed -E "$sed_expr" "$SIMD_ANTT" >"$work/Simd.antt"
    if cmp -s "$SIMD_ANTT" "$work/Simd.antt"; then echo "Missing mutation $label" >&2; exit 1; fi
  else
    sed -E "$sed_expr" "$INST_RT" >"$work/inst.rt"
    if cmp -s "$INST_RT" "$work/inst.rt"; then echo "Missing mutation $label" >&2; exit 1; fi
  fi
  if verify_once "$work/Simd.antt" "$work/inst.rt" >/dev/null 2>&1; then
    echo "FAIL: negative control $label was NOT rejected!" >&2
    exit 1
  fi
  echo "Rejected valid-32-bit semantic mutation: $label"
}

# 1. Valid 32-bit wrong register: `mov z1.b, w7` (0x052038e1) -> `mov z1.b, w6` (0x052038c1 = 85997761)
check_mut "wrong-register-w6" simd '/^encode_ext_word ew_dup_z1_w7/s/85997793[[:space:]]+-- 0x052038e1/85997761   -- 0x052038c1/'
# 2. Valid 32-bit wrong addressing register: `ldr q0, [x9, x10]` (0x3cea6920) -> `ldr q0, [x9, x11]` (0x3ceb6920 = 1022060832)
check_mut "wrong-addr-reg-x11" simd '/^encode_ext_word ew_ldr_q0/s/1021995296 -- 0x3cea6920/1022060832 -- 0x3ceb6920/'
# 3. Valid 32-bit wrong operation: `eor z0.d, z0.d, z1.d` -> `orr z0.d, z0.d, z1.d` (0x04613000 = 73478144)
check_mut "wrong-op-orr-for-eor" simd '/^encode_ext_word ew_eor_z0_z1/s/77672448[[:space:]]+-- 0x04a13000/73478144   -- 0x04613000/'
# 4. Valid 32-bit emitter drift in `inst.rt` alone (`mov z1.b, w7` -> `mov z1.b, w6`)
check_mut "emitter-only-drift" inst 's/0x052038e1/0x052038c1/'
