# Local qualification record

The inputs are the preserved upstream release r1-3237c1, the Nix pins
in flake.lock and the fork's experimental sources. The target is Linux
x86-64 with AVX2. The following are separate checks.

* AnTT stage 0 built in release mode for musl with the pinned allocator
  replacement. SHA-256 was
  `a1d9be4a450361c1fa0f6385043427e91fa6a8fbb375661a8f3712cb57d1e727`.
  Build phase CPU was 982.293 seconds user and 50.328 seconds system.
  Elapsed build time was 14m33s, excluding input fetches.
  A fresh Nix rebuild reproduced the output. It used 1009.900 seconds
  user and 35.121 seconds system CPU, 14m41s elapsed.
* The standalone checker with `--no-cache` accepted five modules and
  60 declarations with zero holes, using native naturals. The tests
  rejected a lost update and a map collision. See [scope](experiments.md).
* The Lua codec passed the frozen differential, finite input tests and
  both measured growth and absolute operation budgets. A changed
  implementation with additional probes failed as expected.
* The two-order example is schedule-independent for final sums only.
  [The bounded experiment](determinism.html#relational-alternative) also detected order-sensitive
  assignment and a buffered outcome absent with immediate stores.
* The [trusted x86 example](determinism.html#local-observations) passed both input variations
  under the native runner and the model. The model build used 1113.853
  seconds user and 650.419 seconds system CPU, 10m43s elapsed.
* Bazel 9.3.1 fetched the pilot's dependencies under the upstream
  module lock. The stage 2 development trial accepted the codec
  and rejected a changed entry at `glyph-returns-goal`. This trial
  checks a single crate and does not link the program proof.

## Compiler bootstrap

> **Note, 2026-12-24:** these digests are for the sources of December 19, before the fork changed the compiler.

Stage 5 matched the entire stage 4 output directory recursively.
The installed compiler SHA-256 was
`d1f3a4fe775e090cf5aea9930d5a35e694679372661772f3e90e0321d9f6937f`.
This is a fixed point for these inputs. The bootstrap does not check
the compiler's own full proof suite.

The five stage functions ran for about 6h11m combined on a shared
host with two build jobs or fewer per derivation. Times below come
from Bash `time` in the build log, rounded to seconds. They exclude
AnTT, fetches, source preparation, installation and the proof suite.
Do not use these times as performance thresholds.

| Compiler stage | Elapsed | User CPU | System CPU |
| --- | ---: | ---: | ---: |
| 1, reference bootstrap | 291m10s | 471m22s | 130m42s |
| 2, linked prover | 50m54s | 56m00s | 3m44s |
| 3, development | 13m52s | 13m15s | 2m21s |
| 4, optimized | 8m39s | 7m04s | 1m51s |
| 5, fixed point | 6m51s | 4m11s | 2m55s |

## Clean rebuild comparison

On December 18–19, 2026, Nix `--rebuild` reproduced AnTT and all five
compiler stage outputs on the same host. Each stage had a fresh build
directory and proof cache, with its pinned inputs and previously realized
predecessor. The stage 5 compiler had the same SHA-256 shown above.
The default `nix build` also selected that output. The five stage times
sum to 6h33m. Some rebuilds overlapped, so this sum does not measure
time from launch to completion.

| Rebuilt stage | Elapsed | User CPU | System CPU |
| --- | ---: | ---: | ---: |
| 1 | 304m58s | 490m18s | 144m00s |
| 2 | 53m54s | 58m41s | 4m05s |
| 3 | 16m08s | 13m59s | 4m04s |
| 4 | 11m04s | 7m15s | 4m11s |
| 5 | 7m18s | 4m08s | 3m26s |

This comparison covers the outputs installed by each derivation.
It does not compare discarded intermediates, rebuild the Rust distribution,
Lean model or Bazel launcher, or establish reproducibility on another
machine. Build reproducibility and [execution determinism](determinism.html)
are separate questions.

## Whole-program result at e08e7b451

`./test` passed locally in 18m33s with the compiler and model already
built. The positive Bazel build ran 59 actions in 993 seconds. Its log
shows `rattle verdict --crate-name pilot` with no `--axiom` argument.
The binary rule lists no foreign code or additional logic axioms and
produced no axiom manifest. Release proof reuse was off. The SHA-256
of both the verdict and the published executable was
`e6fab53ed5b5f3c55db445342a725d6d8cd56a8ee48cd27d6cf0556b903004cd`.
The [caller](../lab/pilot/src/main.rt) returned zero. It checks the
recovered bytes 0, 32 and 65, three known spellings and rejection of
a valid byte followed by an incomplete two-byte character.

Changing just entry zero from 0xc2b7 to 0xc2b6 in the implementation
made the second build fail the theorem for `glyph` at
`at specs.codes byte ≡ Some result`. The proof harness checks this
specific failure. A tool error would fail the experiment.

The verdict covers the contracts against the packed-word specification,
including total functions under the upstream semantics. Two misses in
the decoder needed an explicit tactic budget after case splitting.
See the [proof terms](../lab/pilot/proofs/Lib.antt). This result still
depends on the upstream trust assumptions and permits resource aborts.
The standalone sequence theorems use separate imports. They are not
linked into the program verdict.

## Deterministic return value of glyph

The [timed follow-up](plan_context/estimates.md#timed-glyph-proof)
uses the original `glyph` contract. For input byte `b`, each normal
return `r` satisfies `at codes b ≡ Some r`. The table is immutable.
If two runs return `left` and `right`, both options equal the same
lookup. Reversing the first equality and composing it with the second
gives `Some left ≡ Some right`. Injectivity of `Some` gives
`left ≡ right`. The [AnTT proof](../lab/pilot/proofs/Lib.antt)
quantifies over both results independently, so it also covers returns
from separate executions.

The [Rattle caller](../lab/pilot/src/main.rt) checks a pair of calls for
an arbitrary byte. The wrapper's postcondition requires equal results.
The executable exercises it on byte 255. The [negative test](../lab/verdict)
flips the low bit only for the second call and requires a failure of
the pair's equality goal. The development checker gave byte 0 as a
counterexample. Its glyph is 49847 and byte 1's glyph is 49839.
The original table corruption control runs separately.

The full suite passed on December 19, 2026. Bazel executed the pilot
verdict with a fresh output root and no additional axiom allowance.
The caller returned zero. Both the published binary and its verdict had
SHA-256 `547cad10c6375499b1b8b27fe7a851dc916a8c62c8ef30cecf05af1c54dd6f9e`.
The changed input failed at `glyph_pair-returns-goal` and the corrupted
table failed at `glyph-returns-goal`.

The observation is the full returned `u32`. This does not assert equal
execution traces, timing or resource outcomes. The original `#[total]`
contract and [upstream assumptions](../rattle/docs/THREAT_MODEL.md)
still apply.

## Loop cost proofs on x86-64 Linux

Start with [one extra read](../lab/codec/costs/README.md). The output
stays the same, but the read breaks a traffic limit. The following checks
also exercise the compiler that handles those proofs.

### Can a loop proof disappear in transit?

The compiler writes a [budget record](../rattle/compiler/proving/prover/src/bounded/inventory.rt)
for a function and reads it back. The last field, `receipt`, tells the
[verdict builder](../rattle/compiler/proving/prover/src/verdict/budgets.rt)
whether to look for a loop proof. The [format proof](../rattle/compiler/proving/prover/proofs/Answers/Budget.antt)
has to agree with both the writer and the reader.

To repeat the focused run after [building the compiler](../rattle/README.md#building-from-source),
run this in `rattle/`. Allow hours for a cold build.

```sh
bazel test --define=checked=off --nocache_test_results \
    //compiler/cli/rattle:rattle_verdict_test \
    //compiler/proving/prover:prover_test \
    //compiler/proving/statements:statements_test \
    //logic/checker/tests:tests_test //logic/checker:checker_test \
    //logic/statements/tests:tests_test //logic/statements:statements_test
```

Here [`checked=off`](../rattle/bazel/checked.bzl) disables importing
proof results from a release. The normal proof actions still apply.

In a disposable copy, make each change below separately, leaving the
proof untouched. Rerun the command with only
`//compiler/proving/prover:prover_test`. Each change stopped the build
while checking the prover theorem. Line numbers refer to this revision.

| Change in `inventory.rt` | Where `Answers/Budget.antt` failed |
|---|---|
| Omit the write of `receipt` | Line 21. The generated field `encode-9` disappeared. |
| Read `receipt` before `count` | Lines 111, 123 and 136. The proof expects the original field order. |
| Read the bit but store `true` unconditionally | Line 137. The stored value must match the bit read. |
| Write `!self.receipt` via a local variable | Line 22. The checker found that `false` would be written as `true`. |

The first change broke a generated name. By itself that failure says
little about the bit's value. The last change keeps the write and flips
the bit.

All seven tests ran and passed before the changes and after restoration.
All 438 entries in the three lists of output hashes matched. Bazel reused
1,639 build actions on the restored run.

### Which compiler has a verdict?

The default [Nix package](../flake.nix) on x86-64 Linux gives you the
[stage 5 compiler](../nix/bootstrap.nix) used to run these checks. The
[bootstrap steps](../rattle/docs/THREAT_MODEL_DETAILS.md#L56) have no
verdict. Stage 4 rebuilt the compiler byte for byte.

Bazel also built a [separate optimized executable](../rattle/compiler/cli/rattle/BUILD.bazel)
from the same compiler source. Its verdict covers `main`'s contract in
MIR subject to 141 axioms for foreign functions. It does not cover the
stage 5 binary. See `bazel-bin/compiler/cli/rattle/rattle.verdict.axioms`.

### Build fingerprints

| Artifact | SHA-256 |
|---|---|
| Stage 4 and stage 5 compilers, identical byte for byte | `d03bb9c1cce88e35f1bfbf2efa9718c44f1e2d84e51d145c095bb1c1a1377ca4` |
| AnTT checker | `bb4a4c5de5f879fe8a6ec19c84d472edc759cbb6324dc348824bf86fdaa53ecc` |
| Separate Bazel compiler with verdict (`rattle.verdict`) | `eeab70f4ce771f6a0ceabad6c23b39e1f90c2b697a36e113eda91a6db9a25024` |
| Verdict assumptions | `44e81556f6d57b9cb33d118e845b869ddfdeb22ffd1b2ff6afc00179483327eb` |

### Compiler suite on December 28

From `rattle/`, `bazel query 'tests(//...)' | LC_ALL=C sort -u` listed
4,468 tests. The SHA-256 of that list, with one label per line, was
`5bd4bcf435f2e908bf4954cf3821e0aa59c6ce24923f7176927a2ece3d284efc`.
We used Bazel 9.3.1 with `--define=checked=off --nocache_test_results`.
The compiler was the stage 5 build listed above. `checked=off`
disables importing prechecked proof results from a release. Bazel
still runs the proof actions and can reuse local build results.
Both tests in `//tests/ffi/large_values` and the single
`//tests/programs:variants_test` passed in separate groups.

Of the remaining 4,465 tests, 4,452 passed on the first run.
Twelve hit an illegal instruction on the host without AVX-512.
[The check of imports in specifications](https://github.com/pmarreck/rattle/blob/f1ec82c8b2d8b38f593867d5ccd31a31b44bfeb1/rattle/compiler/lemmas_test.sh)
hit its 600-second timeout. It passed in 3 seconds in isolation with
the files largely in memory. We observed almost no disk reads during
those 3 seconds. A separate trace counted 52,047 successful opens,
including directories and repeated opens. The same check on an earlier
revision ran outside Bazel and spent much of its time waiting for I/O.
The timeout is
consistent with slow reads of files that were not in memory. We lack
disk samples from the timeout itself.

Before repeating the entire group, we read all 17,799 inputs under
`compiler/` and `tools/` to compare their contents with the candidate
tree and warm the filesystem cache.

The repeat executed all 4,465 tests, reusing 39,089 build actions and
no test results. The process count matches two sandbox runs per test.
We count this as a repeat of the tests only. The evidence for the
proofs comes from the original builds. The import check took 3.6
seconds. The same 12 AVX-512 cases were the only local failures.
Across all three groups, 4,456 tests passed locally.

On a second Linux machine with AVX-512, the 12 tests all passed.
Eight programs returned 0 and matched their expected output files.
Four returned the expected 7 and wrote no output. The
[SHA-256 list](avx512.sha256) covers the 12 binaries, their 12 test
scripts and two expected output files. After building the same targets,
run `sha256sum -c ../docs/avx512.sha256` from `rattle/` to compare them.
We tested the files from the first run on that processor, then checked
that the repeat produced byte-for-byte identical test files.

**December 30 update.** A separate build action now packs the sources
into one stream. The timed test reads that stream. Packing still takes
time outside the test's 600-second limit.

On the revised code, `./test` passed. It checked imports in 20,757
checkout files and ran refusal controls.

The test must also work with cold files under load. In our planned
[storage trial](lemma-imports.md), a direct scan read a fresh copy
from storage and passed in 1.96 seconds. The load was 20.63. We
required a load above 25. An earlier scan at a load of 170.29 took
3.08 seconds. Linux charged both scans about 48 MB of input. We
set the criteria for cold reads and load after the earlier run.

We then ran `//compiler:lemmas_test` three times in the Linux sandbox.
All three passed with cached test results disabled. These runs show
repeatability. Copying the stream could already have warmed the original.

[B03a](../PLAN.md) remains open. The full compiler and proof-checker
suites on the revised code are still pending.

### A development check with the wrong proof

We tried PrintableBinary with the whole crate, then with
`--only roundtrip_byte` and `--only main`. All three development
checks passed. We replaced the proof of the encoder loop with the
natural number 1. The whole crate and `--only roundtrip_byte` both
failed at `encode_slice-loop-goal`. Restoring the proof let
`--only roundtrip_byte` pass again. These trials check the type of
the proof. They leave the comparison with linked helper bodies to
the full build.

### AnTT workspace

From the repository root, `JOBS=16 lab/checker-tests/run` ran the
checker workspace on x86-64 Linux. Across 328 Rust test summaries,
9,815 tests passed, none failed and 60 remained ignored. None were
filtered out. The names and their active or ignored status matched an
earlier inventory for the same AnTT sources. Four programs outside
those totals also passed. Two compared repeated checks in one session
and parallel runs with their reference runs. The other two exercised
limits and insufficient stack space.
