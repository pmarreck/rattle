# Preserve relative symlinks by collecting each subtree under its original root.
{ lib, root ? ../. }:
let
  inherit (lib.fileset) unions difference toSource;
  a = root + "/antt";
  r = root + "/rattle";
  x = root + "/x86-model";
  cargo = unions [ (a + "/crates") (a + "/kernels") (a + "/tools/agda2antt")
    (a + "/third_party") (a + "/Cargo.toml") (a + "/Cargo.lock") (a + "/rust-toolchain.toml") ];
  model = unions [ (x + "/x86/antt") (x + "/x86-user/antt") (x + "/third_party") ];
  # Preserve full compiler sources. Artifact headers include the source hash
  # even in the reference stage. Proof modules are still Bazel inputs.
  compiler = difference r (unions [
    (r + "/examples") (r + "/tests") (r + "/tools") (r + "/docs")
    # Library tests run from the full Bazel checkout. They are separate
    # programs, outside the crates used to bootstrap the compiler.
    (r + "/library/arena/tests") (r + "/library/bump/tests")
    (r + "/library/core/tests") (r + "/library/heap/tests") (r + "/library/std/tests")
  ]);
  profile = r + "/compiler/cli/rattle/profile.txt";
  theory = unions [ (a + "/lib") (a + "/port") (a + "/third_party") ];
  checkerFiles = unions [ cargo (r + "/bootstrap/steps.sh") (r + "/bootstrap/for-musl.sh")
    (r + "/bootstrap/image/for-antt") (r + "/bazel/rust.bzl")
    # The mimalloc replacement imports two sibling modules by path.
    (r + "/bootstrap/image/allocator.rs") (r + "/bootstrap/image/memory.rs")
    (r + "/third_party/llvm-libc/bootstrap/image/memory.rs") ];
  stageFiles = n: unions [ cargo theory model
    (if n > 3 then compiler else difference compiler profile) ];
  leanFiles = unions (map (p: x + "/${p}") [ "x86/lean" "x86/example" "x86-user/lean"
    "x86-run" "x86-demo" "third_party" "lake-manifest.json" "lakefile.lean" "lean-toolchain" ]);
  pilotFiles = unions [ (root + "/lab/pilot") (root + "/lab/simd/amd64") (root + "/lab/metal/amd64") (root + "/lab/limit-cpus") (root + "/lab/verdict") ];
in {
  checker = toSource { inherit root; fileset = checkerFiles; };
  stage = n: toSource { inherit root; fileset = stageFiles n; };
  lean = toSource { root = x; fileset = leanFiles; };
  inherit cargo model checkerFiles stageFiles leanFiles pilotFiles;
}
