# Exercise both upstream hash checks with a changed model body in a disposable
# copy. Only the model, locks and scripts participate in this check.
{ pkgs, sources }:
pkgs.runCommand "rattle-model-locks" {
  src = pkgs.lib.fileset.toSource {
    root = ../.;
    fileset = pkgs.lib.fileset.unions [
      sources.model ../rattle/bootstrap/steps.sh ../rattle/bootstrap/mounts/generate.sh
      ../rattle/compiler/backend/refinement/model/source/model.lock
      ../rattle/logic/linux/table/model.lock ../rattle/bazel/rust.bzl
    ];
  };
} ''
  cp -r "$src" fixture
  chmod -R u+w fixture
  cd fixture/rattle
  source bootstrap/steps.sh
  file=x86/antt/X86/Base/Bits.antt
  write_call_table build/good/src
  printf '\n-- changed model body\n' >> "../x86-model/$file"
  if (write_call_table build/bad/src) >table.log 2>&1; then exit 1; fi
  grep -F "$file in the model of x86 differs" table.log
  if bash bootstrap/mounts/generate.sh >model.log 2>&1; then exit 1; fi
  grep -F 'build/x86-model.new/x86/Base/Bits.antt: FAILED' model.log
  touch "$out"
''
