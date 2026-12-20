# Compile the unmodified dependencies of the opt-in MIR filter once.
# A change to the restriction only recompiles the last crate and relinks.
{ pkgs, sources, bootstrap }:
pkgs.runCommand "rattle-filter-dependencies" {
  src = sources.stage 5;
  nativeBuildInputs = [ bootstrap.antt bootstrap.rattle ];
} ''
  cp -r "$src" source
  chmod -R u+w source
  cd source/rattle
  patchShebangs bootstrap bazel compiler reference
  source bootstrap/steps.sh
  set -euo pipefail
  export ANTT_CACHE_DIR="$TMPDIR/proof-cache"
  generate_sources
  mkdir "$out"
  for crate in $(crates compiler/cli/verified); do
    if [[ $crate != compiler/cli/verified ]]; then
      echo "Building $crate"
      source_step rattle "$out" "$crate" object
      source_step rattle "$out" "$crate" interface
      source_step rattle "$out" "$crate" codegen-interface
    fi
  done
  # The policy directly uses the MIR types already compiled for codegen.
  { dependencies compiler/cli/verified; echo compiler/mir; } |
    while read -r dep; do name "$dep"; done > "$out/dependencies"
  test -s "$out/mir.interface"
''
