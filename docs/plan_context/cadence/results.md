# Build isolation and timing

Use the [development commands](../../experiments.md#editing-one-component)
to check a live edit. The [original investigation](../rebuilds.md) records
the candidate filters and unmodified builds. Measurements here use the
same shared x86-64 Linux workstation, with two jobs per build.

## Dependency checks

The common source used to include 59,141 files. Actual Nix source trees
for the new derivations have the following sizes. These count files and
symlinks, excluding toolchain closures. The time saved depends on which
inputs actually change.

| Input | Files | Example that now leaves it unchanged |
| --- | ---: | --- |
| AnTT executable | 2,948 | Compiler MIR |
| Stages 1–3 | 33,389 | Optimization profile |
| Stages 4–5 | 33,390 | Examples, tests, Lean runner |
| Lean runner and demo | 727 | AnTT compiler crate |

Stages 4 and 5 exclude 25,751 files (43.5%). Removing the two allocator
modules broke the checker build. Both modules and the linked memory
implementation are required. Changes to the shared Rust crates affect
the checker and embedded image. MIR changes affect all stages because
the compiler hashes the source of the complete graph. The runner now
has a separate packaging step for its Linux loader. Without it the
machine check failed in the Nix sandbox on a missing FHS interpreter.

For each row below, I appended whitespace to a different file in a
private copy of the inputs. I compared the seven component derivation
paths and the pilot source path against the unedited copy. No other
path among those eight changed. This measures which results need work
on a cache miss. The complete acceptance suite always runs fresh checks.

| File under lab | Changed paths |
| --- | --- |
| codec/bytewise.lua | codec, growth |
| codec/character_map.txt | codec, growth, proofs |
| codec/measure.lua | growth |
| determinism/admit.lua | effects |
| determinism/schedules.lua | schedules |
| proofs/src/Codec.antt | proofs |
| machine | machine |
| pilot/src/main.rt | pilot |
| pilot/proofs/Lib.antt | pilot |
| verdict | pilot |
| pilot/src/table.rt | codec, pilot |
| pilot/specs/Lib.antt | codec, pilot, proofs |

[Boundary assertions](../../../nix/boundaries.nix) check these memberships
and the upstream partitions. A separate [mutation check](../../../nix/locks.nix)
changed the body of Bits.antt. Both the model and syscall table locks
rejected it.

## Estimate log

All times below use the workstation clock in EST. The [plan](PLAN.md)
records original agent work allowances, excluding long builds. Intervals
below include waiting and overlap. Adding them would double count time.

| Step | Work estimate | Start on 2026-12-19 | Finish | Observation and next estimate |
| --- | ---: | --- | --- | --- |
| Partition and launch | 1 h | 13:51:56 | 14:00:39 | 8m43s through allocator correction and relaunch. Allow 10–25 min for a similar filter edit with a known graph. Qualify separately. |
| Seed and fallback | 1.5 h | 13:54:27 | 15:22:35 | 1h28m08s through real automatic selection. Driver controls passed by 13:57:06. Allow 10–20 min to implement a comparable pin, plus one seeded run. |
| Component checks | 1 h | 13:56:32 | 14:18:30 | 21m58s including tools. Allow 10–30 min for comparable isolation with warm tools. The growth fixture needed writable files in its private copy. The repackage and machine check took 16s after the 14m43s Lean build. |
| Private Bazel edits | 1.5 h | 13:57:58 | 14:22:17 | 24m19s through restored executable. Allow 25–40 min from cold, 2–5 min warm for a similar three-edit exercise. Check fresh acceptance separately. |
| Qualification | 1 h plus builds | 13:58:51 | 22:42:52 | 8h44m01s with overlapping builds and two integration corrections. Allow 7–10 h including tests for the next clean run. |

## Warm commands

On December 19 at 14:18 EST, all seven live commands passed with tools
already provisioned. Each row is one invocation, with the machine row
including both native runs and six modeled executions. These are
observations for estimating work. Timing does not decide acceptance.

| Command after ./dev | Elapsed seconds | User CPU | System CPU |
| --- | ---: | ---: | ---: |
| effects | 0.025 | 0.007 | 0.018 |
| schedules | 0.025 | 0.006 | 0.019 |
| policy | 0.342 | 0.125 | 0.221 |
| codec | 0.133 | 0.103 | 0.031 |
| proofs | 2.992 | 4.672 | 0.435 |
| growth | 1.185 | 0.260 | 0.629 |
| machine | 2.186 | 0.566 | 1.549 |

## Pilot edit

The first development pilot ran 59 actions in 20m47s including setup.
I changed the caller input from 255 to 254 in a private copy. Bazel
reused 52 actions, ran seven and produced different executable bytes.
The command returned zero in 45.177s (38.112s user, 39.580s system).
Giving the second call a different input failed the expected agreement
obligation in 34.274s. I restored the checkout link, ran the glyph trial
in 22.590s and recovered the original executable digest in 40.378s.
A competing nonblocking lock attempt failed during the initial build.
The private workspace remained separate from acceptance.

## Bootstrap measurements

The seeded Nix command finished at 15:21:46 EST after 81m31.630s
including the wait for the new AnTT checker. The five stage functions
used 62m17s in total. Allow 65–100 min for a seeded compiler rebuild
when AnTT is ready, plus separate acceptance checks. This is a forecast
from one full build. The original [reference builds](../../results.md)
took over six hours each. A warm automatic selection took 39s during
another Nix evaluation. Repeated component commands avoid that cost.

| Seeded stage | Elapsed | User CPU | System CPU |
| --- | ---: | ---: | ---: |
| 1 | 1m25s | 0m22s | 1m17s |
| 2 | 27m57s | 29m26s | 3m21s |
| 3 | 15m06s | 13m44s | 3m08s |
| 4 | 11m00s | 7m39s | 3m32s |
| 5 | 6m48s | 4m09s | 2m55s |

The seeded stage 1 output differs from the original reference.
Stages 2–5 matched the original installed Nix archive hashes. The
stage 4 and 5 directories compared equal before installation. The
final SHA-256 matched the [pin](../../../nix/seed.sha256). The driver
tests cover absent and mismatched seeds, forced reference, strict
seeded failure, automatic recovery and failure of both paths using
a recording substitute for Nix. The real driver selected the seeded
output when the pin was present.

## Reference comparison

The fresh reference command ran from 13:58:51 to 22:10:34 EST on
December 19 (Nix command time 491m41s). This included building the
checker and all five stages. I compared the Nix archive hashes and
recursively compared the installed trees for all six outputs with
the independently rebuilt [original baseline](../../results.md#clean-rebuild-comparison).
All six matched. This is a clean rebuild across two different input
partitions on one host. I did not do another identical eight-hour
build of the filtered partition. The final executables from both
paths had SHA-256
`d1f3a4fe775e090cf5aea9930d5a35e694679372661772f3e90e0321d9f6937f`.

| Reference step | Elapsed | User CPU | System CPU |
| --- | ---: | ---: | ---: |
| Checker | 18m18s | 20m45s | 0m55s |
| 1 | 357m15s | 569m17s | 163m17s |
| 2 | 65m07s | 64m18s | 11m10s |
| 3 | 20m37s | 15m26s | 7m23s |
| 4 | 15m02s | 8m13s | 7m03s |
| 5 | 12m33s | 4m55s | 7m50s |

Budget 7–10 hours for a new reference run with acceptance on this
shared host. The previous two full builds and this one varied in CPU
and elapsed time. The two paths overlapped, shared one checker and saw
different loads. The timings compare observed runs. They do not predict
a fixed speedup for future edits.

The first integration attempt exposed a host restriction on copying
immutable sources. The mutable growth and policy fixtures now run from
the checkout as well as in their isolated Nix derivations. The next run
identified a Bazel loading dependency on AnTT crates and kernels, so
the suite uses the same source set as stage 5 plus the lab. Neither
fix rebuilt the compiler. The final complete `./test` ran from 22:15:35
to 22:42:52 EST (27m16s command time, 38m02s user and 8m57s system).
It passed the isolated checks, exercised all 59 fresh pilot actions,
ran the executable and rejected both bad input and bad table controls.
Allow 20–35 minutes for a similar complete run with the compiler ready.
