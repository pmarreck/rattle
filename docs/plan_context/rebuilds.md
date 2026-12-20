# Which changes should trigger a rebuild?

See the [implemented commands](../experiments.md#editing-one-component) and [measurements](cadence/results.md). The investigation below describes the original baseline.

Investigation on 2026-12-19 against `4e7f67e1c`, Linux x86-64. The
experiments used disposable inputs and existing Nix tools. The default
build, full test entry point and push checks are unchanged.

**Start by separating tests, then narrow build inputs.** A lab edit
already reuses the compiler. Its main recurring cost is the fresh Bazel
proof build. Conversely, an edit to a Rattle example currently changes
the input of AnTT and all five compiler stages. Moving tests alone would
leave that six-hour cost in place.

## Focused checks available today

From the checkout root, prepare the pinned tools once. Repeat just the
last command while editing the lab with the same tools.

```sh
mkdir -p .nix-out
nix build --no-update-lock-file --max-jobs 1 --cores 2 .#antt .#lua -o .nix-out/unit
PATH="$PWD/.nix-out/unit/bin:$PWD/.nix-out/unit-1/bin:$PATH" bash lab/check
```

Provisioning took several minutes here even with the binaries cached.
Keep the links for repeated edits. Refresh them when the toolchain or
its pinned inputs change.

This runs the codec differential, effect filter, scheduling tests,
standalone proofs and negative proof controls. Three runs in a reduced
workspace took 3.90, 3.24 and 3.15 seconds after provisioning. Only
LuaJIT, AnTT and shell utilities were on the path. For a single effect
or scheduler edit the individual scripts also run directly with the
pinned `luajit`. Use `./big_o` for profiling. Keep `./test` for
acceptance, including the machine runs and the fresh Rattle verdict.

## Which checks changed in an isolated Nix experiment?

I built four independent derivations and then changed one file at a time
in twelve copies of the lab. I appended a newline and compared derivation
paths for those checks plus the source path for the Rattle pilot. A
changed path means Nix would need that result again without a cache hit.
This measures invalidation, not test duration or twelve complete builds.

| Edit under `lab/` | Changed among the five measured paths |
| --- | --- |
| `codec/bytewise.lua` | Codec |
| `codec/character_map.txt` | Codec and standalone proofs |
| `determinism/admit.lua` | Effect filter |
| `determinism/schedules.lua` | Scheduler |
| `proofs/src/Codec.antt` | Standalone proofs |
| `pilot/src/main.rt`, `pilot/proofs/Lib.antt` or `verdict` | Pilot source only |
| `pilot/src/table.rt` | Codec and pilot source |
| `pilot/specs/Lib.antt` | Codec, standalone proofs and pilot source |
| `codec/measure.lua` or `machine` | None of these five. Run profiling or the machine check respectively. |

The codec check reads both representations of the table. A change to
the canonical map must still pass both comparisons before acceptance.
The proof project needs `antt/lib` **and its symlink targets**. The
initial sandbox failed on missing `std.Path` and other imports.
Including `antt/third_party` in the same tree restored all 60 checked
declarations and both negative controls. A symlink to the checkout
would have concealed this dependency.

## Incremental program verification

I changed the input of the `glyph_pair` caller from 255 to 254 in a
private Bazel workspace, restored the correct table, and rebuilt
`//pilot` with the same pinned compiler and output root. The new
executable had a different SHA-256 and returned zero. The action log
confirmed a new `rattle verdict --crate-name pilot` invocation.

| Pilot build | Actions executed | Reused | Bazel elapsed |
| --- | ---: | ---: | ---: |
| Earlier fresh build | 59 | 0 | 1,041.200s |
| Edited caller with private output root retained | 7 | 52 | 144.199s |

The comparison saved 52 actions and about 15 minutes. It covers one
successful edit on a shared host. A development loop can retain a
private workspace per checkout, serialize access, and let Bazel track
declared inputs. For a quick trial use `//pilot:pilot.dev`. For a
program result build `//pilot`. Keep `--define=checked=off`, use a
fresh output root for acceptance and never copy trial caches into it.

## Compiler builds

The [bootstrap derivations](../../nix/bootstrap.nix) all receive the
same 59,141 files. A second pass through the pinned Nix filesets found
the following candidate inputs. Counts represent files, not predicted
time savings. Validate the partitions with clean builds before adoption.

| Consumer | Candidate files | Boundary to verify |
| --- | ---: | --- |
| AnTT executable | 2,945 | Keep Cargo workspace members, kernels, vendored sources, toolchain, allocator and musl build scripts. Adapt the shared pre-build hook to the smaller tree. |
| Reference compiler and later stages | 33,631 | Remove 19,914 AnTT mathlib, fixture, documentation, benchmark and editor paths, 4,894 Rattle test, example, tool and documentation paths, and 702 unrelated model paths. Keep these available to the tests that use them. |
| Lean model and demo | 727 | Keep Lean roots, Lake inputs, runner, demo, third-party sources and `x86/example`, required by the default Lake target. |

The conservative compiler partition excludes **25,510 files (43%)**.
A representative MIR source belongs only to the compiler partition.
All 52 runner paths belong only to the Lean partition. AnTT elaborator
changes affect both the checker and compiler. Keep the 576 locked x86
model paths and their targets, including 54 links into third-party code.
Retain both upstream model lock checks. Test moving the optimization
profile into stages 4 and 5 only. Do not remove a directory just because
it is called `proofs`. Some contain runtime Rattle sources.

Stage 1 compiles 76 crates, but [source hashing](../../rattle/bootstrap/steps.sh)
walks the full compiler graph of 209 crates, excluding the hash crate
itself from the digest. [Artifact headers](../../rattle/compiler/cli/src/header.rt)
reject incompatible versions. Preserve the hash even when an edit
affects a crate outside the first 76.

### Faster development bootstrap

In a Nix sandbox I added a comment to `compiler/mir/src/body.rt`,
regenerated inputs, and used the [upstream seeded path](../../rattle/bootstrap.sh)
with the previously built compiler, checking its recorded SHA-256 first.
I kept the two-job limit, mounts and source hashes. The stage function
compiled and linked a stage 1 executable in **1m13.869s** (21.608s user,
65.239s system). The Nix command took 1m59.155s. The earlier unseeded
stage function took [291m10s](../results.md#compiler-bootstrap).

This changes the trust assumption. The experiment stopped after stage 1.
It establishes neither a final compiler speedup nor output parity.
Keep any seeded package separate and pin the previous compiler
independently of the edited sources. Pointing it at the current default
package would pull the full rebuild back in. Never reuse the bootstrap
work directory across edits. [The evaluator](../../rattle/bootstrap/modules.sh)
can skip work by filename alone.

## Implementation order and acceptance

1. **Isolated checks and a private Bazel workspace** (1–3 agent hours
   plus checks). Promote the four experimental checks to Nix targets.
   Give profiling and the trusted machine demo their own inputs. Keep
   the cross-table test and rerun the twelve edit cases above. Test
   concurrent invocations and verify a broken caller fails after a
   successful cached build.
2. **Component source filters** (3–8 agent hours plus clean builds).
   Require the same compiler digest on the unmodified baseline, full
   stage 4/5 equality, a successful independent rebuild and the full
   suite. Assert that docs, examples and Lean-only edits leave compiler
   derivations unchanged. Verify that a real compiler source edit
   changes them and that a locked-model mutation still fails. Run the
   affected component tests even if the compiler is reused.
3. **Optional seeded compiler for iteration** (3–8 agent hours plus
   builds). Compare the final compiler from both paths on identical
   inputs before relying on the shortcut. Keep the original reference
   bootstrap for release qualification. The [agent estimates](estimates.md)
   assume the current build until these checks pass.

For the first determinism restriction, keep the effect policy separate
from the typed MIR reader. Test synthetic calls, cycles, nested effects,
unresolved calls and [`ChooseBits`](../../rattle/compiler/mir/src/rvalue.rt)
without rebuilding the compiler. Exercise a second adapter against
actual MIR using the [existing reader](../../rattle/compiler/cli/verified/src/back.rt).
The [MIR crate](../../rattle/compiler/mir/BUILD.bazel) has a manual
`//compiler/mir:mir_test` target. Its ordinary build omits that proof.
Enforcement requires checking the exact MIR consumed by code generation.
A separately serialized sample supplies test evidence only.
