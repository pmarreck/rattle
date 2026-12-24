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
