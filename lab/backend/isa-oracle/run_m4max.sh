#!/usr/bin/env bash
# Hardware qualification only (outside pure Nix CI): executes all 28 verified ARM64 NEON +
# Apple M4 Max FEAT_SME2 raw `.inst` 32-bit encodings directly on physical Apple M4 Max
# silicon (local on aarch64-darwin or over SSH to `$1`, default `m4max`) plus 2 valid-32-bit
# silicon negative controls (`eor -> orr` on both NEON and SME2).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
host="${1:-m4max}"

run_remote='
set -euo pipefail
work=$(mktemp -d)
trap "rm -rf -- \"$work\"" EXIT
cat > "$work/arm64_oracle.c"
clang -O2 -Wall -Wextra "$work/arm64_oracle.c" -o "$work/arm64_oracle"
"$work/arm64_oracle"

echo "=== Negative control 1: valid-32-bit SME2 eor -> orr (0x04613000) MUST fail on M4 Max silicon ==="
clang -O2 -DSME_XOR_WORD=0x04613000 "$work/arm64_oracle.c" -o "$work/arm64_bad_sme"
rc=0
"$work/arm64_bad_sme" >"$work/bad_sme.log" 2>&1 || rc=$?
if [[ $rc -eq 0 ]] || ! grep -qF "ARM64 SILICON ORACLE FAIL [sme2_eor]" "$work/bad_sme.log"; then
  echo "ERROR: M4 Max oracle failed to catch SME2 eor->orr!" >&2
  cat "$work/bad_sme.log" >&2
  exit 1
fi
echo "M4 Max SME2 negative control PASS: $(cat "$work/bad_sme.log")"

echo "=== Negative control 2: valid-32-bit NEON eor -> orr (0x4ea11c00) MUST fail on M4 Max silicon ==="
clang -O2 -DNEON_XOR_WORD=0x4ea11c00 "$work/arm64_oracle.c" -o "$work/arm64_bad_neon"
rc=0
"$work/arm64_bad_neon" >"$work/bad_neon.log" 2>&1 || rc=$?
if [[ $rc -eq 0 ]] || ! grep -qF "ARM64 SILICON ORACLE FAIL [neon_eor16]" "$work/bad_neon.log"; then
  echo "ERROR: M4 Max oracle failed to catch NEON eor->orr!" >&2
  cat "$work/bad_neon.log" >&2
  exit 1
fi
echo "M4 Max NEON negative control PASS: $(cat "$work/bad_neon.log")"
'

if [[ "$(uname -s)-$(uname -m)" == "Darwin-arm64" ]]; then
  bash -c "$run_remote" < "$here/arm64_oracle.c"
else
  ssh -o BatchMode=yes "$host" "bash -c $(printf '%q' "$run_remote")" < "$here/arm64_oracle.c"
fi
