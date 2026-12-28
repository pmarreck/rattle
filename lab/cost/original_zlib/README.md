# Counting turns in the original Rattle zlib

How many times can a search through 15 code lengths take the next shorter
length? In [Code::find](../../../rattle/examples/zlib/common/src/code.rt)
we tried starting a counter at 14 and subtracting one each time through the
loop. The proof has to show that the subtraction can never go below zero
under the function's contract. It works with 14. With 13 the proof fails.

**These are copies with counters.** We have yet to prove a limit for the
unmodified search, the table builder or the whole codec. One turn can do
many operations. These figures say nothing about CPU instructions or memory.

## What ./test checks on x86-64 Linux

[check](check) runs AnTT on this library. The two complete definitions of
`find` in [Identity](src/ExactMir/Identity.antt) come from printed compiler
intermediate code (MIR). [Find.functions](src/Pruned/Find.antt) relates
their trees of possible operations for every argument list. Follow the
same choices and answers on both sides. The counted copy can stop at a
fault. Otherwise the next operation, choice or return agrees, including
its data. In particular the last unsuccessful loop test still happens.

[Copy.program](src/Simulation/Copy.antt) assumes the original definition is
at a given function ID and replaces it there. [Move.move](src/Simulation/Move.antt)
covers one thread step with related caller stacks. We still have to link
this to the actual crate and its contracts, follow machine runs and rule
out an early fault in the copy. There is no such comparison for `Table::fill` yet.

The test compares the printed definitions with [recorded hashes](terms.sha256),
requires 87 deliberate changes to fail at the named proofs, then checks
the restored sources without a cache. This trusts the printer, the choice
of terms, SHA-256 and AnTT with its natural number, character and string
extensions. A matching hash cannot establish which crate supplied a term.

[examples](examples) recreates the changed files and checks their
[hashes](examples.sha256). **It does not run the compiler on the four
variants, the added lemmas or the symbol changes.** Those results come
from separate runs.

## Separate compiler experiments

We ran the compiler's `contracts` and `theorem` commands for the copies
using an experimental stage 5 compiler with SHA-256
`916fd23651d2636235812c8c00e5491e915930be26d585bd9af99ea269865099`.
Other tests failed on that candidate. It was never released.

| Copy | Counter | Result |
|---|---:|---|
| Code::find | 14 | Passed with one more equation in the loop invariant and the existing proof steps |
| Code::find | 13 | Failed at `overflow_sub-fuel` (at least one unit left) and `loop-code-preserved` (restore the invariant) |
| Table::fill | 300 | Passed with an extended proof and a counter shared by the levels and symbols loops |
| Table::fill | 299 | Failed at both fuel subtractions and two other proof steps in Table.antt |

A refusal does not establish that the larger number is necessary.

We invoked the two compiler commands directly. We have yet to try the
following Bazel commands for these four copies or to repeat the runs with
a released compiler. Results may differ. To try the compiler built from
this revision, use a fresh disposable checkout for each row.
Follow the [build instructions](../../../rattle/README.md#building-from-source).
From the repository root run the corresponding block. Substitute 13 or 299
for the refusal cases. The scripts edit the copy in place.

```sh
lab=lab/cost/original_zlib
luajit "$lab/find/variant.lua" rattle/examples/zlib/common 14
(cd rattle && bazel build --define=checked=off --define=variant=faster //examples/zlib/common)
```

```sh
lab=lab/cost/original_zlib
luajit "$lab/fill/variant.lua" rattle/examples/zlib/inflate 300
luajit "$lab/fill/proofs.lua" rattle/examples/zlib/inflate
(cd rattle && bazel build --define=checked=off --define=variant=faster //examples/zlib/inflate)
```

Here [checked=off](../../../rattle/bazel/checked.bzl) asks Bazel to check
the proofs locally. Look for the expected proof errors in the smaller
cases. A build failure for another reason does not reproduce the result.

## Two more experiments

We built each of these separately with the same experimental compiler.
Use a fresh copy for each. [Budget](lemmas/Budget.antt) gives conditional
bounds on visits, given facts such as a path through the blocks. Deriving
the required traces from actual executions remains open.

```sh
lab=lab/cost/original_zlib/lemmas
spec=rattle/examples/zlib/lemmas/specs
git apply --directory="$spec" "$lab/add.patch"
cp -r "$lab/Budget" "$lab/Budget.antt" "$spec/"
(cd rattle && bazel build --define=checked=off --define=variant=faster //examples/zlib/lemmas)
```

[progress.patch](progress.patch) proves that the position in the bit
stream advances at three points in symbol decoding. Replacing strict
increase with equality in those three claims failed at all three.

```sh
git apply --directory=rattle/examples/zlib/inflate lab/cost/original_zlib/progress.patch
(cd rattle && bazel build --define=checked=off --define=variant=faster //examples/zlib/inflate)
```

## Licenses

The zlib lemmas in `lemmas/`, the patches, `examples` and the scripts
in `find/` and `fill/` use Apache-2.0. So do the adaptations of upstream
MIR in `src/Boxed/Find.antt`, `src/ExactMir/Identity.antt` and
`src/Control/First.antt`. The general proof machinery in the rest of
`src/` and the test driver `check` use AGPL-3.0-only.
