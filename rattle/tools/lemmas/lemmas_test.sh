#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0
# Modified in this fork to read bundled source files.

# Fails if a clause or a spec names a module of some crate's lemmas/, which a reader of specs may skip.
# A path also names each module on the way, since those decide what it means.
set -euo pipefail
export LC_ALL=C

# Bazel passes the declared groups as one stream. Keep file boundaries intact.
inputs=$PWD/tools/lemmas
mkdir "$TEST_TMPDIR/lemmas"
cd "$TEST_TMPDIR/lemmas"
touch passing others parents trusted
gawk -f "$inputs/lemmas_scan.awk" "$inputs/lemmas.names" "$inputs/lemmas.sources" ||
  { echo "Invalid lemma inputs"; exit 1; }
lemmas=$(sed 's,[./]Lib$,,; s|/|.|g' names | sort)
[ -n "$lemmas" ]

# Only one proof may say that antt accepted a project. A lemma here could pass that on to any other.
passing=$(cat passing)
[ -z "$passing" ] || { echo "These could pass on \`accept\`:"$'\n'"$passing"; exit 1; }

# No proof may learn that `AnttMayPanic` holds. Only its own module could tell, or another of that name.
marker=$(grep -vE '^(--.*|)$' marker)
others=$(cat others)
[ "$marker" = $'pub AnttMayPanic : Type 0\nAnttMayPanic = Unit {0}\nis_true : AnttMayPanic\nunfolding AnttMayPanic\nis_true = tt' ] && [ -z "$others" ] ||
  { echo "Keep \`AnttMayPanic\` true and opaque."; exit 1; }

whole='Rattle\.\w+\.specs\.Lemmas(\.[A-Z]\w*)+'
short=$(sed -E "s/$whole//g" trusted | { grep -E '\bLemmas(\.[A-Z{]| as )|\b(use|from) \S*\bLemmas([ )]|$)|specs\.\{[^}]*\bLemmas\b' || test "$?" = 1; })
[ -z "$short" ] || { echo "Write each module's whole path:"$'\n'"$short"; exit 1; }

# A file can name its children by their last word, unless it only lists them.
parents=$(cat parents)
[ -z "$parents" ] || { echo "Move the children of these to specs/Lemmas/:"$'\n'"$parents"; exit 1; }

paths=$(grep -oE "$whole" trusted | sort -u)

# Whoever imports such a list can reach its children by a short path.
lists=$(awk -F. '{ path = $1; for (i = 2; i < NF; i++) print path = path "." $i }' <<< "$lemmas" | sort -u)
found=$(printf '%s\n' "$lists" "$paths" | sort | uniq -d)
[ -z "$found" ] || { echo "Import a child of these by its whole path:"$'\n'"$found"; exit 1; }

named=$(echo "$paths" | awk -F. '{ path = $1; for (i = 2; i <= NF; i++) print path = path "." $i }' | sort -u)
found=$(printf '%s\n' "$lemmas" "$named" | sort | uniq -d)
[ -z "$found" ] || { echo "Move these to specs/Lemmas/, with what they import:"$'\n'"$found"; exit 1; }
