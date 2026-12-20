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
