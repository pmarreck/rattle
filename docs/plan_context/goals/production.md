# When a PLAN item is ready to ship

Someone who did not work on the change should be able to use it safely and
verify its promises from a clean checkout. This applies to every open item
in [PLAN](../../../PLAN.md), including one promoted from an idea.

Count progress only on the program the goal names. Keep the
[unmodified zlib build](../../../rattle/examples/zlib/) as the reference.
Describe the proposed opt-in variant as **the original zlib code with our
own allocator**. Disclose any changes to the CLI contract and fallible
allocation paths. Link the [allocator decision](../cost/allocator.md)
and report the exact build used. The same rule applies to PrintableBinary
and `cr_rsqrt`. Small programs can test compiler
rules. Keep them out of progress counts, public claims and milestones.
Before adding a rule, name the function in the real program that needs it.
If there is no such function, the rule waits.

**Build general solutions.** Use zlib to find gaps. Every `#![bounded]`
rule, generator and check must work across Rattle programs. Use the same
loop rule with each author's `left` expression. Derive calls, types,
lifetimes and method bindings from the program and its contracts. Never
select proof rules by application name, function ID or table position.
If a program falls outside what the checker can prove, explain the refusal.

Label code specific to one program or function as an experiment. Record
its removal in PLAN and exclude it from feature progress. Before calling
a solution general, run it unchanged on a second program with no
application crates in common. For the linked proof generator, use
[PrintableBinary](../../../lab/codec/printable_binary/). It shares
`core` with zlib and has its own bounded entry point. Check the generated
proofs and the refusals on both programs.

**"zlib is proved" may be written only when the bound holds from the entry
of the whole `decompress` program, with every request it makes.** Proved
inner functions are reported by crate. For the reference, use "N of 536
functions" and the [function list](../cost/decompress_requests.md).
For each variant, recompute the denominator from its own linked bodies,
including cleanup, before reporting any count. Keep allocator and library
rows separate from zlib rows.

**Open requirement for processor selection.** Record the processor target
and the implementation selected for every priced call. For example, the
experimental bound for `checksum::block` covers the Rattle body selected
for `x86-64-v3`. The build for `x86-64-v4+vbmi2+vnni+vpopcntdq` selects
assembly. Its cost remains unproved. Before reporting a program bound,
check that the certificate covers every selected implementation. Refuse
the certificate if any implementation lacks a matching proof. Test both
processor selections with the same source and request.

## How to choose the next task

Run `plans` from the repository root. Work on the first unmet requirement in
the current sequence. For the first goal, use `plans --filter-tags '#bounded-release'`.
B01 checks the CI service. If source fetching is externally blocked, record
that fact and continue the independent local checks. Missing required CI
results still prevent final qualification. B02 produces the candidate and
the local test inventory. B03 consumes both and decides the loop release.
Keep the production decision B22 open until its prerequisites have evidence.
An individual task can deliver a tested component without completing its parent.

Answer questions as they come up. Record proposals in `plans --ideas` unless
the owner explicitly changes priority or the current task needs them.
Preserve holds and approvals. If a prerequisite fails, keep its dependents
open, record what failed and fix the prerequisite first. A flaky check or
an incorrect public claim takes priority over feature work.

A real program can reveal a missing rule. For example, a zlib loop might
reload its bound from memory. Keep the smallest reproducer and the original
case. Prove when that value stays fixed, reject a mutation that changes it,
then rerun both cases. This refines the general rule. A counter inserted in
a copy or a proof for one input cannot finish the rule or the codec.

## Evidence for every checkbox

Work on [upstream zlib](../../../rattle/examples/zlib/) for the codec.
Keep its correctness proofs and add the limits there. Before writing Rattle,
read the [Rattle](../../../skills/rattle/SKILL.md) and
[AnTT](../../../skills/antt/SKILL.md) guides. Read the latter before
writing AnTT proofs independently.

- State the usable result, inputs, failure behavior, targets and assumptions.
  Show where another person or agent can find the supported interface and
  reproduce the result without a private patch or an unpublished compiler.
- Supply the evidence the promise calls for. For a proof, check the actual
  statement and the exact artifact it covers. For a test, identify the cases.
  For a speed claim, verify outputs and compare repeated CPU measurements
  on comparable hardware. Report elapsed time separately.
- Exercise a positive case and a meaningful negative control. Show that the
  control fails for the intended reason. Retain coverage and original contracts.
  Missing evidence, skipped required cases and unexplained failures keep the
  item open.
- Build with the pinned Nix inputs. Run the full local `./test` for code
  changes, any required suites it does not yet invoke, and the applicable
  hardware checks. For documentation alone, verify claims, references and
  plan consistency. Obtain independent review of public claims before pushing.
- Record the delivering revision, reproducible commands, evidence and review
  in the item or its linked context. Verify the published revision and required
  CI results before closing the item with `plans finish`. A later change to a
  premise, binary or target reopens the affected claim until it is verified again.

For every push, update the newest day of the [devlog](../../../site/src/DevlogData.elm).
Describe what readers can verify and what remains unfinished. Say a cost was
checked until a proof covers the count as stated. Have an independent agent
check changed claims against the evidence and name the reviewer in the commit.
Correct false public claims immediately in a separate change.

## What can depend on bounded

The [counting criteria](../cost/proving_the_count.md#done-means) cover every
prefix of the actual linked execution. For a verified bound, missing evidence
must fail the verdict. A report may describe a compiler estimate, but that
estimate cannot discharge a promise. Check that every declared limit has a
corresponding obligation, including symbolic limits, calls and recursion.
Keep [peak and retained memory](../cost/memory_limits.md) distinct from bytes
accessed. Require a proof of termination under the stated progress assumptions.

The proposed first native target is Linux amd64. For native use, derive instruction counts, actual frame sizes and memory
limits for the exact code on the claimed targets. Check the case where there
is too little stack before the first I/O. Hardware samples test the model.
They cannot establish an upper bound for all inputs. A target without this
evidence stays unqualified. The two programs still need their own proofs on
both architectures after the mechanism ships. The ARM64 translation and
its resource bounds belong to N04 and N05, outside the amd64 gate.

B17 records whether the MIR count is proved. B18 through B21 cover the
additional native and whole-program obligations. Report these separately.
Finish both and qualify the release at B22. The owner's next priority
is [binary64 reciprocal square root](rsqrt.md), ahead of the two codecs.
A defect in a machine model used by a proof blocks that proof immediately,
even if the general model review comes later. An original zlib or
PrintableBinary test can refine the rule without requiring the full codec
release as a prerequisite.

## Current order

Complete the open `#bounded-release` items in PLAN order through B22. Use the
production criteria above. Use real programs to expose and verify missing
rules. Preserve the original guarantees. Start R01 only once B22 ships.
An experiment, a passing subset or a checked estimate leaves the corresponding
proof obligation open.
