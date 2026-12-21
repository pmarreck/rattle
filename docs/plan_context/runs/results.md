# How much stack does a complete program need?

The [example](../../../lab/determinism/mir/shared.rt) starts at 42, toggles
the low bit and toggles it back. The answer is easy. Proving that the
program reaches it under every allowed schedule also requires accounting
for every call, return, pause and possible stack failure.

**For this program, 320 bytes suffice under the modeled amd64 calling
convention.** Count from just before the call to main. In the linked
baseline executable, exactly 320 bytes passes the deepest check. With 319
the first call to flip takes the overflow branch. This is the minimum
reservation required by those guards. Some reserved slots are never used.

| Call | CALL pushes | Saved RBP | Reserved below RBP | Added | Total live |
| --- | ---: | ---: | ---: | ---: | ---: |
| main | 8 | 8 | 80 | 96 | 96 |
| twice | 8 | 8 | 96 | 112 | 208 |
| first flip | 8 | 8 | 96 | 112 | 320 |
| second flip | 8 | 8 | 96 | 112 | 320 |

The first flip releases its 112 bytes before the second starts. Adding
the sizes of all calls would give 432, overestimating the peak.

## What AnTT proves

Run `./dev runs` on amd64 Linux. This isolated check uses the upstream
MIR machine and no compiler bootstrap.

1. [Progress](../../../lab/determinism/runs/src/Progress.antt) proves
   that assignments initialize the destination and preserve initialization
   of other slots. It covers byte literals, Boolean operations and
   same-type integer complement, bitwise operations and comparisons across
   widths and signedness. Integer results fit the type or comparisons
   return a Boolean. [Control](../../../lab/determinism/runs/src/Control.antt)
   handles sequencing without a late method, branch selection, block exits
   and early returns. It computes the select example for every byte.
2. [Fixture](../../../lab/determinism/runs/src/Fixture.antt) gives the
   three reachable functions to Rattle's own MIR linker and proves that
   the admitted call graph matches its lookup table.
   [Calls](../../../lab/determinism/runs/src/Calls.antt) uses a bounded
   traversal that follows the actual continuations and checks the reservation
   at each call depth. Unsupported nodes or insufficient proof fuel fail.
   [Return](../../../lab/determinism/runs/src/Return.antt) constructs a
   successful execution in the upstream semantics from this calculation.
3. [Invariant](../../../lab/determinism/runs/src/Invariant.antt) checks
   every possible transition from the reachable states. There is one
   thread, no external events, no memory allocations and no sleepers.
   A scheduled step decreases the remaining count. The only reachable
   halt with sufficient room returns 42. The 13 scheduled steps include
   four calls, four reservations, four returns and a halt.
4. [Fair](../../../lab/determinism/runs/src/Fair.antt) rules out deadlock
   and fair infinite runs. A pause consumes no steps of that count. The
   sole thread remains runnable until the halt, so fairness eventually
   forces another decrease. There is no upper bound on elapsed time or
   pauses. The theorem `proved` supplies the agreement, safety and
   successful witness required by `Goal program outer_id`.
5. [Capacity](../../../lab/determinism/runs/src/Capacity.antt) extracts
   the call and return sequence and restores the previous charge at
   each return. It proves an exact decision for every natural byte budget.
   Below 96 the first failed check is main, from 96 through 207 it is
   twice, and from 208 through 319 it is flip. At 320 or more all fit.
6. [Policy](../../../lab/determinism/runs/src/Policy.antt) restricts the
   upstream choice at each frame reservation to the result of comparing
   the live byte demand with the budget. For every budget at least 320,
   `safe` and `cover` prove both directions between metered execution
   and the previous sufficient-room condition on reachable finite paths.
   `possible` shows that a real returning path survives. `result` proves
   the only finite outcome and `terminates` excludes fair nontermination.
   The original [overflow counterexample](../domain/results.md#one-program-two-endings)
   remains valid on the unrestricted machine.
7. [Cutoff](../../../lab/determinism/runs/src/Cutoff.antt) proves the
   converse on machine executions too. For every byte budget, `exists`
   constructs an execution. The theorem `outcome` proves that all metered
   halts agree with the prediction and leave an empty event trace. Below
   320 the outcome is stack overflow. From 320 up it is a return of 42.
   Theorems `live` and `finite` exclude deadlock and endless fair runs,
   including for undersized budgets. Theorem `agrees` connects that
   outcome to the independent call trace calculation.

The frame charges are specific to this call graph. Every depth after main
costs 112 bytes here. Arbitrary programs need distinct layout evidence for
each callee and a bound over all paths. The conditional proofs do not
automatically establish typing, initialization or progress for all
programs accepted by the experimental compiler.

## What changed after inspecting the compiler input

The [small example](../../../lab/determinism/domain/src/Witness.antt)
uses IDs 0, 1 and 2 and reuses one result slot. The compiler emitted
different IDs, two result slots for twice and eight additional locals
per function. Using the output value alone would miss the discrepancy.
Both versions return 42.

We kept the MIR stream between the two stages of
[compile](../../../lab/determinism/mir/compile). In a private copy of
the [filter](../../../lab/determinism/mir/restrict.rt), we printed
`item.id()`, `item.item().get()` and each statement from `AllStatements`
for the three reachable functions. Printing the function alone hides the
body. The ordinary filter compiled the same stream to an identical ELF.

| Decoded function | Item ID | Operations in order |
| --- | ---: | --- |
| main | 12930405624297993497 | Store twice(42) in slot 0. Return slot 0. |
| twice | 12737980428323728824 | Pass slot 0 to flip and store the result in slot 2. Pass slot 2 to flip and store its result in slot 1. Return slot 1. |
| flip | 2336932497912388111 | XOR slot 0 with 1 into slot 1. Return slot 1. |

The proof now uses those IDs, parameters, locals and bodies. The fourteen
negative controls include replacing the read of slot 2 with slot 0. Both
are bytes, so admission succeeds, but the result becomes 43 and the
execution proof fails. The [driver](../../../lab/determinism/mir/check)
requires the digest in Fixture before passing the stream to the backend.
An incorrect digest stopped compilation with no output.

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| MIR with core and hints | 7,838,187 | `d1fc1e3d963ce8640ec653bfe4919a4a54e348c9c40218a5262e6bed932fd6a6` |
| Experimental baseline ELF | 145,368 | `8411e5781c1da44ae35ea8046a76736446ab0c2961ab5584467db7c9c2206392` |

At this stage the transcription was trusted. The [subsequent proof](../transport/results.md)
decodes the application and proves agreement after linking with a
disjoint library and successfully initialized statics. Extracting the
bytes from the complete stream remains a separate check.

## What the executable adds

Run `./dev --refresh mir` after updating the launcher, then `./dev mir`
on subsequent edits. The [driver](../../../lab/determinism/mir/stack)
compares all 204 bytes of the three application functions and three bytes
of the trap handler against [Image](../../../lab/determinism/runs/src/Image.antt).
It checks both the text section and the corresponding load segment.
AnTT checks the byte lists against fixed encodings for the frame sizes,
overflow branches, relative calls, spills and returns. Changing the second
call target or shrinking main's frame fails the comparison.

The native probe embeds those same bytes at the same relative offsets.
It sets R15 to the incoming stack pointer minus a chosen budget. It checks
return status, stack and frame pointer restoration and a sentinel just
outside the reservation. All nine budgets (0, 95, 96, 207, 208, 319,
320, 321 and 1024) run with and without a single preflight check.
Without preflight, the six short cases reach INT3. Preflight refuses
them with status 100 before calling main. The other cases return 42.

**There is a reason to check before entry.** CALL writes a return address
and the prologue saves RBP before testing R15. A failing guard can come
after a write outside a very small logical budget. The harness supplies
a real mapped stack even for the short cases. Its setup and sentinel are
outside the measured region. A real entry point must establish accessible
space before any such write. The test assumes valid, nonwrapping addresses
in the positive signed address range. It excludes runtime startup, loader
space, signals and OS resource use.

The [ARM64 experiment](../arm64/stack.md) implements the same calculation
in hand assembly with a 32-byte peak and a preflight check. Different
frame layouts explain the different budgets. Neither number is a general
measure of the efficiency of the architecture.

## Where the backend theorem stops

The restricted compiler still emits an unproved ELF. The following
obligations also apply when moving to a verified build.

1. [IsBuiltFrom.is_compiled](../../../rattle/compiler/backend/codegen/specs/Program.antt)
   takes closure of the actual linked crates. Use the real Linux system
   call table, compilation limits, entry signature and executable bytes.
   The projected program omits the system call table. It cannot establish
   that premise for the complete build.
2. [IsExecutableOf.runs](../../../rattle/compiler/backend/refinement/linux/specs/Executable.antt)
   needs a safe launched source and valid host and start conditions. The
   launch can add input statics. Prove safety even for the unrestricted
   MIR machine. A fault has no corresponding process status.
3. [Shows and Explanation](../../../rattle/compiler/backend/refinement/behavior/src/Behavior.antt)
   map the returned byte to exit 42 and stack overflow to an overflow
   status. Both here have empty application syscall traces. The
   explanation relates a fair process that is never killed to a fair
   MIR run with a clock that keeps advancing. It permits an overflow
   explanation. It does not assert that the MIR run obeys our meter.
4. To rule out that explanation, prove a startup space guarantee and
   the stack effects of the decoded instructions, including writes
   before a guard. Show the resulting machine execution admits a metered
   explanation. Justify the [runtime and environment assumptions](../../../rattle/compiler/backend/refinement/README.md#what-is-assumed)
   separately. No time or whole-process memory bound follows here.

## Measurements

Times are EST on December 20, 2026. Work started at 17:43:11. The
breakdown was recorded at 17:43:32. Intervals overlap where a check ran
during another edit. These are agent elapsed times with a built compiler
and proof checker, including focused checks. Full acceptance is separate.

| Work | Original estimate | Interval | Elapsed |
| --- | --- | --- | --- |
| Local reads and integer operators | 5–15 min and 10–25 min | 17:43:11–17:44:57 | 1m46s |
| Sequencing, branches and returns | 5–15 min and 15–30 min | 17:44:57–17:45:44 | 47s |
| Link calls and follow continuations | 30–90 min | 17:45:44–17:46:23 | 39s |
| Construct a returning execution | 20–60 min | 17:47:50–17:48:11 | 21s |
| Agreement on all fair runs, including that witness | 40–120 min | 17:46:23–17:49:12 | 2m49s |
| Frame cost and peak over the trace | 15–40 min each | 17:49:12–17:50:12 | 1m |
| Inspect the ELF, compare bytes and run probes | 15–40 min | 17:43:32–17:43:52 and 17:50:12–17:52:48 | 2m56s |
| Connect the byte policy to successful executions | Within stack estimate | 17:53:04–17:54:36 | 1m32s |
| Extend to all budgets, including aborts | 5–15 min, added at 17:59:39 | 17:59:39–18:02:11 | 2m32s |
| Check the new boundary control with all proofs uncached | 5–10 min including review | 18:02:24–18:03:01 | 37s for the check |

Boolean cases finished at 17:45:31. The byte literal proof took another
13 seconds starting at 17:54:36. At 17:52:09–17:52:36 the first ten
negative controls passed. At 17:54:55–17:55:28 one new mutation failed
for an unrelated missing import. Replacing the mutation with a direct
change from strict to non-strict comparison made AnTT reject the intended
theorem. All 12 then passed at 17:55:42–17:56:14. The next uncached
check admitted 183 declarations across 16 modules with 110 dependency
modules and rejected 13 deliberate errors, including accepting 319 bytes.

| Investigation | Estimate | Interval | Elapsed |
| --- | --- | --- | --- |
| Capture the exact input, replay it and inspect the decoded calls | 30–90 min | 18:04:13–18:05:28 | 1m15s |
| Replace the small example in the execution proof and link the projection | 10–20 min | 18:06:24–18:07:36 | 1m12s |
| Pin the serialized file and reject changed input | 5–15 min | 18:07:36–18:09:13 | 1m37s |
| Fresh execution proof and all 14 negative controls | Within preceding estimate | 18:10:03–18:10:43 | 40s |

The resulting check admitted 195 declarations in 17 modules and loaded
111 dependency modules with no cached proofs. Allow 3–8 minutes next
time for another small projection using the same MIR reader. A verified
decoder is a separate task.

For another example with the same operations and one thread, budget
2–5 minutes for local rules, 3–8 minutes for calls and the invariant,
3–8 minutes for a resource policy and 3–8 minutes for executable probes.
Most time went into connecting proofs and checking their assumptions.
These estimates depend on reuse of the existing semantics and lemmas.
They do not cover arbitrary programs, additional instructions or the
compiler correctness theorem.

The 2–6 hour allowance to investigate a verified executable remains
provisional. Allow 30–90 minutes to trace the exact backend input,
60–180 minutes to connect the first machine transitions and 30–90
minutes for mutation and runtime controls. The byte tests above supply
evidence for that investigation. They leave the formal link open.

Mapping observations to the backend theorem took 7m59s during the same
investigation from 18:04:13 to 18:12:12, against the two-hour allowance.
Allow 10–25 minutes for a similar review of another existing theorem.
The machine proof and test estimates still need their own measurements.

## Full checks

The initial amd64 run from 17:55:23 to 18:02:55 failed after 7m32s.
During the Nix import we added the Cutoff module. The snapshot saw the
updated import and missed the new file. Further projection experiments
used a private copy until the updated proof checked.

Both completed amd64 runs were within the 30–50 minute estimate per
fresh suite. The first ran from 18:03:15 to 18:43:38 (40m22s by the
shell timer). It covered the smaller certificate with 183 declarations.
The final run from 18:44:03 to 19:14:47 (30m44s) checked the compiler
projection, 195 declarations, 14 negative controls, the MIR fingerprint,
18 native stack probes, both linked mutations and the existing compiler
and SIMD suites. The [ARM checks](../arm64/stack.md#combined-checks)
passed on both systems.

Total elapsed time from starting work through final acceptance was
**1h31m36s** against the six-hour allowance for this example. For
comparable work with the checker and compiler built, allow 15–30 minutes
for changes and focused checks and 30–50 minutes per fresh amd64 suite.
Finish staging the source before starting the full check to avoid
repeating it when the snapshot changes.
