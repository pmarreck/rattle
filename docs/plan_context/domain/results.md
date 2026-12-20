# What the byte proofs cover

Run `./dev domain` on amd64 Linux. The [harness](../../../lab/determinism/domain/check)
checks the AnTT declarations and five false statements without a cache.
The checker and MIR semantics come from the upstream tree at
`3237c1496bb7566637d2bacf51c67d8c984d4e56`. The project enables AnTT's
native natural number, character and string extensions.

## The scalar entry

[Entry.antt](../../../lab/determinism/domain/src/Entry.antt) spells out
the body of `flip(x: u8) -> u8 { x ^ 1 }` from the
[accepted fixture](../../../lab/determinism/mir/shared.rt). It assigns
the result to local 1 and returns a copy. The context uses the upstream
x86-64 target, an empty environment, no additional declarations and a
type depth limit of 64. The function needs no external calls.

For **every** natural number below 256, `all_bytes` proves that
`run_function` yields the single return tree containing the input XOR 1.
There are no intervening requests, choices or faults. The proof discharges
the input and output type checks using the bound on byte XOR. The
`unique` lemma shows that any two such pure returns at the same input
agree. Changing 42 to 43 changes the return from 43 to 42, and
`different` proves that the two trees differ.

[Scalar.antt](../../../lab/determinism/domain/src/Scalar.antt) also shows
how two states with equal reads give identical XOR actions, even if other
locals differ. For a binary32 NaN without specified bits, `choice_action`
instead exposes an unbounded choice. Payloads 0x7fc00001 and 0x7fc00002
are distinct. The [refusal fixture](../../../lab/determinism/mir/choice.rt)
passes zero, so it demonstrates the filter's conservative rejection of
the operator. The NaN proof uses a different input.

The proofs use hand-written MIR. They do not establish that the compiler
produced exactly this body, that the outer calls in `twice` and `main`
agree, or that all accepted programs are deterministic. The
[vector proof](../simd/results.md) also leaves the scalar filter unchanged.

## Timing

On December 20, 2026 (EST), the first two [steps](PLAN.md) had a combined
allowance of five agent hours. They took **12m06s** through the first
uncached checks and refusals, including overlapping SIMD work.

| Step | Original | Start | Finish | Elapsed |
| --- | ---: | --- | --- | ---: |
| Map XOR and choice to the upstream semantics | 2 h | 07:49:15 | 07:50:38 | 1m23s |
| Equal reads, complete scalar function and changed-input witness | 3 h | 07:50:38 | 08:01:21 | 10m43s |
| Strengthen to all bytes and connect to the packed contract | Additional | 08:06:16 | 08:07:24 | 1m08s |

The first integrated check admitted 40 declarations across five modules with 92
dependency modules. It refused a wrong result, an OR reference and a
swapped pair of lanes. The full release check is timed separately.
For another straight-line helper with an existing arithmetic lemma,
allow 10–30 minutes with a warm checker. For the next syntax inventory
allow 30–90 minutes for operands and expressions and 1–2 hours for
statements and calls, down from two and three hours. Revisit at the first
proof about a resolved call. The all-program estimate still lacks that data.

## Which programs can enter the proof?

[Admission](../../../lab/determinism/domain/src/Admission.antt) expresses
the scalar restrictions independently in AnTT. It covers copies, constants,
complement, bitwise operators and comparisons, and requires strict mode for
binary expressions. It checks writes, returns, conditions, both branch
bodies, block exits, direct calls and the entire remaining statement list.
Unsupported variants require evidence of falsehood. An unused pointer slot
is legal. Accessing it is outside the subset.

[Closure](../../../lab/determinism/domain/src/Closure.antt) keeps duplicate
definitions when looking across units. The selected entry must have no
parameters and return a byte. Every marked function has exactly one
definition. Every call from it must go to a marked function of lower rank.
A certificate may mark more than the reachable set. Shared callees are
legal. Cycles cannot descend in natural numbers forever.

[Witness](../../../lab/determinism/domain/src/Witness.antt) gives a
certificate for a hand-written version of the three functions in
[shared.rt](../../../lab/determinism/mir/shared.rt) across two units. It
also admits a block with two possible exits and rules out a hidden loop,
a nondeterministic choice, an indirect call, a generic call, a pointer
read, duplicate definitions and a missing definition. Flattening all
ranks or writing to the pointer slot must break the certificate.

The compiler has distinctions that these semantic types omit. For example,
the filter checks both constant encodings and requires a start entry.
The domain has one constant form and no resumable entry tag. Correspondence
to the compiler, initialization and typing still need separate evidence.

All times below are EST on December 20, 2026. The original expression
and statement estimate was 5 h, revised to 1.5–3.5 h. The first syntax
and graph definitions shared a check from 09:32:53 to 09:33:33 (40 s).
The original resolution, closure and ranking budget was 2 h each.
The inhabited and rejected cases passed at 09:37:06, 4m13s from the
first definition, including integration work. An independent uncached
check ending before 09:44:06 took 16.34 s, accepted 82 declarations and
refused all five mutations. The [ARM reruns](../arm64/results.md#integrated-checks)
confirmed those results. Budget 5–15 minutes for another syntax case
with a comparable witness. The work to prove a call executes correctly
has yet to be measured.

## One program, two endings

Even a function whose entire body returns 42 can stop before producing
that byte. [Budget](../../../lab/determinism/runs/src/Budget.antt)
constructs two executions with the **same program, invocation, initial
memory, frame and empty trace**. Both take the first call. Then one
obtains its frame, returns to the caller and halts with 42. The other
takes the upstream machine's `exhausts` step and aborts with stack
overflow. AnTT checks both `MayEnd` witnesses, proves the outcomes
distinct, and uses them to refute unconditional final-state agreement.

The [admission certificate](../../../lab/determinism/domain/src/Closure.antt)
for this program and the [link](../../../lab/determinism/runs/src/Link.antt)
to the machine's function map are explicit. This example has no statics,
external calls, generic arguments or choice expressions. Excluding
nondeterministic expressions alone cannot establish the stronger promise.

### The corresponding binary experiment

The restricted compiler accepted [answer.rt](../../../lab/determinism/mir/answer.rt).
In the linked ELF examined on December 20, `app::main` started at
0x17000. It saved RBP at RSP minus eight, then proposed a stack pointer
another 80 bytes lower. At 0x17011 the signed less-than branch after
`cmp rax,r15` targeted `_overflow` at 0x17260. That path contains INT3
and UD2. The normal path loaded 42 at 0x1701a, restored the stack and
returned. The startup code set R15, called main and passed RAX to
Linux's exit-group syscall.

The [check](../../../lab/determinism/mir/frame) compares the entire
disassembled main, the trap, the limit setup and the call through the
final syscall. In a private copy it changes the JL opcode to JGE,
leaving 42 intact. Only that branch may differ. This is evidence of
the guard in one executable. It proves neither that the guard can fire
on a normal host launch nor that the compiled program refines the
hand-written MIR. The experimental filter still emits unproved code.
A resource proof has to cover the save **before** the comparison,
the signed address arithmetic, the caller's return address and all
nested frames, and justify the limit initialized by startup.

### What counts as agreement

Run `./dev runs` on amd64 Linux. The [isolated check](../../../lab/determinism/runs/check)
uses the upstream machine semantics and has no compiler dependency.

* [Live](../../../lab/determinism/runs/src/Live.antt) compares every
  scalar slot, including whether it contains a value. This conservative
  choice covers future reads. Unused pointer slots may differ. A typed
  read must succeed at the point of use and a write must have the type
  of the declared scalar target. The examples show an irrelevant
  difference, a missing value and an invalid write.
* [Observe](../../../lab/determinism/runs/src/Observe.antt) fixes the
  program, target, invocation and platform definitions. At a call
  boundary it compares arguments and caller continuations exactly.
  The first subset must show that it makes no external requests. The
  statement quantifies over every allowed placement, reply and schedule.
* Sufficient resources excludes just the discretionary `exhausts`
  transition. Explicit aborts and faults remain visible. This premise
  describes a set of runs. It does not establish a physical stack bound.
  The proof shows that the normal example remains possible and the
  particular exhaustion step is excluded.
* Finite outcomes and ordered event lists must agree exactly, including
  abort kinds. Deadlock has its own trace and cannot agree with a halt
  or an endless execution. For fair, never-halting runs without deadlock,
  every finite event prefix of either must occur in the other. Pauses
  may differ. Unfair starvation is outside that statement.
* `Goal` requires agreement, safety and a real returning execution with
  a byte below 256 and no events. `consequence` proves that such a goal
  forces every admitted finite halt to have exactly that result and
  trace. Constructing a goal for every accepted program remains open.

[Rule](../../../lab/determinism/runs/src/Rule.antt) proves the first
preservation result. For every admitted scalar expression, evaluation
agrees in related states and produces either a pure value or a fault.
The proof works uniformly over the operand widths and operators using
upstream evaluation. A successful computation and a valid write on one
side suffice to show matching assignments and related successor locals.
Proving that typing and initialization always provide those premises
is separate work.

The five negative checks change an observed scalar, change the expected
result of the entered function, allow resource exhaustion, exclude every
step, and make a binary operator use its first operand twice. Each must
fail at its designated theorem. Excluding all steps breaks the successful
execution witness. That guards against a vacuous statement.

### Further measurements

Times are EST on December 20, 2026. Work overlapped the first full build.
Task budgets are the original agent estimates unless marked revised.

| Work | Estimate | Start | Finish | Elapsed |
| --- | ---: | --- | --- | ---: |
| Find both endings in the actual machine semantics | Within 6 h for outcomes | 09:38:50 | 09:40:28 | 1m38s |
| Typed reads, valid writes and equality of live slots | 6 h + 3 h | 09:40:39 | 09:41:16 | 37 s |
| Caller equality, platform, finite and infinite outcomes, constrained witness | 5 h plus remaining outcome work | 09:41:30 | 09:42:14 | 44 s |
| Link the admitted example and derive the byte consequence | Part of 4 h for examples and controls | 09:42:25 | 09:43:18 | 53 s |
| Separate project and four refusal controls | Remainder of that 4 h | 09:43:18 | 09:43:58 | 40 s |
| Inspect the emitted scalar ELF | Exploratory | 09:46:31 | 09:47:21 | 50 s |
| Compare instructions and invert the guard | 10–25 + 5–10 min | 09:48:48 | 09:50:09 | 1m21s |
| Expression evaluation, effect exclusion and assignment preservation | Revised 15–35 + 15–40 min | 09:52:28 | 09:53:53 | 1m25s |
| Uncached run with all five controls | Within the preceding budget | 09:54:25 | 09:54:40 | 15 s |

The final standalone run checked 64 declarations over 106 dependency
modules. For the next related rule, allow 5–15 minutes for a local lemma,
10–30 minutes for sequencing and branch composition and 15–45 minutes
for an initial direct-call proof. Allow 10–25 minutes for another finite
machine witness with a new control case. These measurements cover
constructing examples and proving local facts. They give little evidence
about induction over unrestricted executions or compiler correspondence.

Native qualification took 4m05s including guest setup and cleanup,
from 14:51:52 to 14:55:57 UTC. The first runs exposed a missing source
dependency, the target of the upstream MiniRust memory symlink. With
the source included, ARM64 Linux passed from 14:55:05 to 14:55:23 UTC
and macOS from 14:55:06 to 14:55:27 UTC. Both initial and forced runs
accepted the same 64 declarations and rejected the five mutations.
The earlier SIMD and domain tests passed on both. The subsequent amd64
suite also removes an unused ARM proof import.

The second fresh amd64 suite on December 20 ran from 10:16:59 to
10:51:49 EST. It took **34m49s** by the shell timer against the revised
30–60 minute allowance. The restricted fixture returned 42, the inverted
branch was detected, all 64 execution declarations passed and all five
controls failed as intended. Both SIMD function images matched and
the existing runtime, verdict and refusal checks passed again.
For the next fresh suite, budget 30–50 minutes under similar conditions.
