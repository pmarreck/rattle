#!/bin/bash
# Copyright 2026 Peter Marreck / Mecha LLC
# SPDX-License-Identifier: AGPL-3.0-only

# The compiler charges other crates a fixed price for some functions of `core`, and compares each price with the
# function's body when it checks `core`. ./bounded.sh tests those rules on small crates that are named `core`. This
# tests that the real one is compared: here one of its functions costs more than its price.
source "$(dirname "$0")/steps.sh"
library=core
core=$work/core
cp -rL "$(dirname "$0")/../../library/core" "$core"
chmod -R u+w "$core"

line='    let address = intrinsics::addr(start) + index * intrinsics::size_of::<T>();'
[ "$(grep -cFx -- "$line" "$core/src/slice.rt")" = 1 ] || { echo "core::slice::element has changed, so change this test"; exit 1; }
costlier='    let (a, b, c, d) = (address, address, address, address);\n    let address = if a == b { c } else { d };'
awk -v line="$line" -v more="$costlier" '{ print } $0 == line { print more }' "$core/src/slice.rt" > "$work/slice.rt"
mv "$work/slice.rt" "$core/src/slice.rt"

mapfile -t specs < <(find "$core/specs" -name '*.antt' -printf '--antt\n%P=%p\n'
  find "$core/proofs" -path '*/proofs/Impls*.antt' -printf '--antt\n../proofs/%P=%p\n')
mapfile -t proofs < <(find "$core/proofs" -name '*.antt' -printf '--antt\n%P=%p\n')
step contracts core "${logic[@]}" --untracked "$core/src/lib.rt" "${specs[@]}"
if ! fails step theorem core "${logic[@]}" --untracked --contracts "$work/core.contracts" "$core/src/lib.rt" "${proofs[@]}"; then
  echo "the real core passed, or failed otherwise, with a function that costs more than its price"
  cat "$work/errors"
  exit 1
fi
grep -qE '`core::slice::element` costs [0-9]+ steps, .* and `core_leaf_cost` charges only 8, ' "$work/errors" &&
  [ "$(grep -c '^error' "$work/errors")" = 1 ] || { cat "$work/errors"; exit 1; }
echo "the real core's prices are compared with its functions"
