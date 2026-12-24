#!/usr/bin/env bash
# Hardware qualification only (outside pure Nix CI): executes verified x86-64 + AVX2
# raw machine encodings directly on physical x86-64 silicon and runs a valid-instruction
# negative control (`vpxor` -> `vpor`).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
CC="${CC:-$(command -v cc || echo "$(nix build --no-link --print-out-paths nixpkgs#gcc)/bin/gcc")}"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

"$CC" -O2 -Wall -Wextra "$here/x64_oracle.c" -o "$work/x64_oracle"
"$work/x64_oracle"

echo "=== Negative control: valid-instruction vpxor (0xef) -> vpor (0xeb) MUST fail on physical silicon ==="
"$CC" -O2 -DXOR_OP_BYTE=0xeb "$here/x64_oracle.c" -o "$work/x64_oracle_bad"
rc=0
"$work/x64_oracle_bad" >"$work/bad.log" 2>&1 || rc=$?
if [[ $rc -eq 0 ]] || ! grep -qF "SILICON ORACLE FAIL [avx2_vpxor]" "$work/bad.log"; then
  echo "ERROR: x64 silicon oracle failed to catch vpxor->vpor mutation!" >&2
  cat "$work/bad.log" >&2
  exit 1
fi
echo "x86-64 silicon negative control PASS: $(cat "$work/bad.log")"
