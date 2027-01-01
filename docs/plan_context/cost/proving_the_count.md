# Proving the cost count

Owner decision, 2026-12-24: the counting itself has to be proved.

## Where we are

`#[total]` has AnTT check that a function ends on every input that meets its `requires`. A `cost` clause can also limit abstract steps, memory traffic and space. In the general case the compiler's `bounded.rt` works out those numbers and AnTT checks that they fit under the clause. A low count can let a false limit pass. The [event proof](#how-the-compiler-asks-for-a-proof) covers part of this job. These examples show why the rest matters.

- Loops that never end were accepted, five ways in one round. Now a function with a `cost` clause that loops or calls itself has to be `#[total]`, so a mistake in the loop rules can't admit one that is endless on an input that meets its `requires`.
- The compiler had a fixed charge for each of the small functions of `core` that it knows. For 187 of them the charge was lower than what the compiler itself computes from the body: all 187 in abstract space, and 26 of them also in steps. For `checked_index_mut` the compiler charged 12 steps and counted 100 in the body, and that count still used some of the low charges. The charge is 102 now.

The second mistake let two published limits pass that the corrected compiler refuses, both in `lab/validator/conjunction_77`. `run` promised at most 256 bytes of abstract space, and the compiler now counts 288. `main` promised 512, and it counts 541. The limits of the 64-byte example, the PrintableBinary library and the now retired example passed with the corrected charges.

The compiler now compares each charge with the body when it checks `core`, and refuses `core` if one is too low. That is still the compiler's own counting. A mistake in its rules would be in both numbers, and the comparison wouldn't show it.

The compiler also missed one step each time a counted loop went back
to its header. The [event model](../../../rattle/logic/statements/src/Budget/Labels/Meaning.antt)
records that return and [charges one step](../../../rattle/logic/statements/src/Budget/Prices.antt).
In [the 77-byte example](../../../lab/validator/conjunction_77/src/main.rt),
the loops start at 1 and 2 and run 76 and 75 times. The compiler
budgets up to 77 returns in each loop. Including those 154 steps
raises the checked limit from 2,186 to 2,340 for `run` and from 2,350 to
2,504 for its caller `main`. A limit that passed before can now be refused.

Describe each limit separately. Say **proved** only where an AnTT proof covers the count and the declared limit. Use **checked** where the compiler still supplies a trusted count. This applies to all space limits.

## Done means

1. A definition in AnTT of what a run costs, over the semantics that Rattle's proofs use (`RattleDenotation` and `RattleMachine`), and not over a copy of it.
2. A theorem for each function with a `cost` clause: every run from a state that meets its `requires` stays within each limit at every point, including a run that hasn't returned yet.
3. `bounded.rt` only suggests terms. If it suggests a wrong one, AnTT refuses the function.
4. No table of trusted costs. A `core` function's cost comes from its own body or its own proved clause.
5. Negative controls that make `bounded.rt` count too low, one for each rule that it has now, and that AnTT refuses without help from the compiler.
6. The threat model no longer lists `bounded.rt`.

## Order of work

Follow the `#bounded-release` items in [PLAN](../../../PLAN.md). The six criteria above cover the MIR count. A production release also needs [memory accounting](memory_limits.md) and [evidence for native limits](../goals/production.md#what-can-depend-on-bounded). A bound on abstract steps alone says nothing about how many processor instructions execute.

For the decompressor, follow the [order of the proof obligations](decompress_requests.md#which-proof-to-attempt-next).

### Checking a change of unit

An eight-byte copy can use one load and one store. A sixteen-byte copy
can use two of each. For B17g, compare the current step count with a
proposal that charges one step per eight bytes or fraction thereof.
Keep a minimum of one step for a copy. Preserve the exemption for call
arguments and results that fit in one word. Report memory traffic in
bytes alongside the steps. Changing the unit cannot make the same
program run faster.

Use one definition for the suggested price and its proof. Before changing
any published count, show both counts on the same inputs. Have the author
and reviewer count `Code::find` and `is_lone` independently by hand.
Recheck all 56 positive fixed PrintableBinary limits. Use the tight
bound for each test, since a published limit can leave room to spare.
Require all 54 step limits and both traffic limits to pass. Reduce each
step limit by one step and each traffic limit by one byte. Require
refusal in every case. Keep the zero-traffic and symbolic checks too.

For B18, derive the instruction bound from the actual lowering. A tail
of one through seven bytes can take three loads and three stores, as
when seven bytes split into four, two and one. Include the worst cases
for 128-bit binary and wide operations and the number of arms at each
switch. An atomic retry needs its own bound even if the abstract charge
for the operation is fixed.

## What the first experiment covers

We tried the [proof](../../../lab/cost/README.md) on 52 real functions.
The [first experiment](../../../lab/cost/experiment/README.md) supplies
its own list of functions and its own extra statements. An author could
leave them out. This makes the experiment useful for reading a proof
but insufficient to enforce a limit.

Consider `roundtrip_byte`, which encodes one byte and decodes the result.
It promises at most 1,536 abstract steps. In the experiment, AnTT accepted
a bound of 183 on the price of the events in every finite run starting
with that call, including runs that stop in the middle. It includes the
work of the functions it calls. We don't know whether any input needs
all 183. This tells us nothing about how many CPU instructions run.

We used the compiler's generated bodies for the PrintableBinary source
in `lab/codec/printable_binary`. The original proof covered 52 of the 55 functions
that declared a step limit then. The other three used slices. Two more functions
opted out. The theorem applies to any interpreter program that has the
specified bodies and types at the stated identifiers, the x86-64 target
and a positive type depth limit. We provide an example table that meets
those conditions. The experiment doesn't establish them for a linked
executable.

The price comes from a log. The proof carries the log through each step
of Rattle's machine semantics. It shows that adding those labels doesn't
change the run. Readers still need to judge which event to record at each
statement and how much to charge for it. At each call, the rest of the
budget has to cover both the function being called and what the caller
does when it returns.

A separate proof limits how often the interpreter moves this call
forward. Each call takes at most four moves of its own to enter, reserve
space for a frame and tables, and return. For a bound of 183 that gives
at most 736 moves, including the initial call. At each point before the
thread returns or faults, it can make another move. If it gets to keep
moving, it must reach a return or a fault within the bound. The machine
can also pause, wake sleepers or stop early for lack of resources.
This proof alone doesn't guarantee a successful return.

The proof rules out explicit memory requests in the 52 functions and
their callees before the interpreter starts cleanup after return.
Reservations are allowed. This leaves out memory used by the interpreter,
the actual stack and the instructions the compiler emits. The proof
doesn't cover the command-line program or zlib.

## How the compiler asks for a proof

If someone accidentally prices a helper at zero, we want the build to
fail even if all the author's tests and proofs pass. There are two places
to check the count.

1. **When checking the crate**, the [compiler](../../../rattle/compiler/proving/prover/src/bounded/proofs.rt)
   builds a row for each selected body with a cost declaration. For a call with
   no generic arguments or extra contract parameters it tries to price
   the body using the helpers it already priced. AnTT reduces the
   [rule](../../../rattle/logic/statements/src/Budget/Plan.antt) on that
   body. It has to get the proposed number or agree that this particular
   table gives no price. When the rule gives a number and the step clause
   is a decimal literal, that number must fit. The same applies when
   all three fields of a cost record are decimal literals. AnTT checks
   equality with the actual clause as a function, before applying it to
   any arguments. A contradictory precondition cannot supply the equality.
2. **At the ordinary linked verdict**, the [checker](../../../rattle/compiler/proving/prover/src/verdict/budgets.rt)
   reconstructs the helper table from the intermediate code that will
   go to the backend. It repeats the count and the literal comparisons.
   It also checks the function and type lookups in the linked interpreter
   program. This matters for types such as `Option` defined in another
   crate. [Auto.deliver](../../../rattle/logic/statements/src/Budget/Auto.antt)
   applies the event, memory and progress results to that program for
   each priced body with a literal step limit.

This path needs an x86-64 interpreter with a positive type depth limit.
A theorem built with `--only` can cover just the selected bodies. For
example, selecting `main` can omit an unused function with its own limit.
Trial and sliced theorems do not supply these proofs. The compiler still
selects which bodies and clauses to submit.
The automatic rule can give no price, for example on a loop or a store.
A [supplied proof](#what-changes-in-report-version-2) can cover some of those cases.
A symbolic limit may still have only the ordinary check. The event
proof alone leaves stack sizes, heap use, cleanup and native code outside
its scope. The [joint proof](#what-changes-in-report-version-3) also
accounts for traffic through cleanup.

## Reading a cost report

Add `--cost-report` to a full `rattle verdict` command with tracked
inputs and no extra axioms. On success the compiler writes a tab-separated
report to standard output. Check the exit status and the final `# end`
row count before using it. The code that prints the report is unproved.

The verdict can include libraries with sliced theorems. For example,
`# sliced core` means the report lists only the functions from `core`
that appear in this link. Their rows say `not-examined`. Even a function
with a declared limit gets that label. Use `no-limit` to find functions
that were examined and have no clause for that resource.

The [report test](../../../rattle/tests/prover/bounded.sh) includes a
function that simply returns its argument. It promises 32 steps. The
event rule gives an upper bound of two, so AnTT can prove it fits.
These are selected columns from that test.

| Function | Declared steps | Events | Step limit |
|---|---|---|---|
| `recorded` | 32 | 2 | proved |
| `identity` | symbolic | 2 | checked |
| `store` | 64 | no-price | checked |
| `generic` | 32 | extra-parameters | checked |
| `legacy` | – | – | no-limit |

`identity` promises `x + 2`. The rule counts the events but leaves the
comparison with that expression to the ordinary cost checker. For
`store` the rule ran and declined to price the memory write. For
`generic` it never ran because the function takes a type parameter.
`legacy` opts out of the limit.

Read each row as a claim about **one call in the x86-64 MIR interpreter**.
A fault or an exhausted resource can still stop the call. A proved step
limit bounds the event count at every point in the call. The separate
`no-access` guarantee ends before cleanup and permits reservations.
The report gives no upper bound on retired instructions, elapsed time,
heap use or native stack use.

### What changes in report version 2

A loop can take a different number of steps for each input. In this
case `events` can say `loop` in place of a single number. The
`step_limit` and `mem_bytes_limit` columns then say `proved`.
`load-store` counts the bytes requested by explicit loads and stores,
even when a request faults. A request for memory and a load from that
memory are different events. All space limits still say `checked`.

For this rule, the compiler makes a goal from the function's own
contract, MIR body and separate step, byte and space clauses. It
currently supports a pair of byte slices as input and output. The
author supplies a proof for the step and byte clauses as functions
of the input length. The verdict rebuilds the table from the linked
program and checks each additional helper body named in the proof.
If any lookup fails, there is no report. Omitting the proof leaves
the ordinary checks in force.

### What changes in report version 3

Read the last column, `traffic`, alongside `mem_bytes_limit`.
The first gives the automatic byte count through cleanup. The second
says whether AnTT proved that count fits the declaration. A dash means
there is no single automatic count. A loop can still have a proved
formula in terms of its input length.

The [joint rule](../../../rattle/logic/statements/src/Budget/Verdict.antt)
checks steps and traffic together, including calls. AnTT checks the
linked function bodies and their types. For example, a helper that reads
eight bytes can consume all eight bytes of the caller's allowance.
Charging the call without the helper's read would let another read slip
through. A `joint` count of zero still permits a zero-byte access.
`no-access` rules out explicit reads and writes before cleanup and
allows reservations.

For the joint rule, a step bound of `n` gives a bound of `4 × (1 + n)`
on counted interpreter moves. For a single awake thread the
[progress proof](../../../rattle/logic/statements/src/Budget/Complete.antt)
allows a return, a fault, an abort at the type depth limit or a failed
stack or table reservation. It gives no guarantee of a successful
return or of how often a scheduler runs the thread.

## What the PrintableBinary report covers

[Reproduce the report](../../../lab/codec/costs/README.md) or open
the [PrintableBinary rows](../../../lab/codec/costs/pb3b.tsv).

For the 56 PrintableBinary functions with limits, AnTT proved all 56
step limits and all 56 traffic limits in the x86-64 Linux MIR link.
The compiler checked all 56 space limits. The link uses a sliced
`core` with four unproved modules, `any-outline-unproved`,
`mem-unproved`, `object-unproved` and `slice-disjoint-unproved`.
No call from those 56 functions reaches a body in the four modules.
This check covers call targets only. It leaves assumptions about types
and specifications in place.

The limits themselves stayed the same across both reports.

| Evidence for one call | Functions | Proved steps | Proved traffic |
|---|---:|---:|---:|
| No explicit access before cleanup | 52 | 52 | 52 |
| Joint count of steps and bytes | 2 | 2 | 2 |
| Loop proof supplied by the crate | 2 | 2 | 2 |

The [original Rattle zlib](../../../rattle/examples/zlib/) has no cost clauses yet.

For PrintableBinary, the proved upper bounds include 40 of 240 steps
for `encode_byte`, 125 of 1,000 for `decode_glyph_raw` and 183 of
1,536 for `roundtrip_byte`. The 52 functions in that group have zero
traffic through cleanup. The joint rule gives `decode_glyph_slice`
176 steps against a limit of 1,280 and `decode_glyph` 280 against 1,384.
Both use their full three-byte traffic allowance in the upper bound.

The two new [loop proofs](../../../lab/codec/printable_binary/proofs/Rows.antt)
use the input length `n` in bytes. The encoder takes fewer than 1,000,000
bytes and needs output room for `3 * n`. The decoder takes fewer than
3,000,000 and needs room for `n`.

| One call | Proved step limit | Proved traffic limit | Checked space limit |
|---|---:|---:|---:|
| `encode_slice` | 300 × n + 28 | 4 × n bytes | 512 bytes |
| `decode_slice` | 1,110 × n + 75 | 4 × n bytes | 784 bytes |

PrintableBinary’s `main` and six generated `Clone` methods have no limit.
The report lists nine sliced core functions without examining their own
limits. Only `slice::len` is reachable from the 56. The bounds for
`encode_slice`, `decode_slice`, `decode_glyph_slice` and `decode_glyph`
include its cost of two steps and zero bytes. The last calls it through
`decode_glyph_slice`.

## Tests to replace

We removed a separate example because we kept confusing its results
with progress on the original zlib. Its seven refusal tests covered these
specific changes. The cases below remain gaps until we exercise them in
the [compiler tests](../../../rattle/tests/prover/bounded.sh) or the original zlib.

- Change the Adler modulus or CRC polynomial while keeping the original specification.
- Replace a loop with recursion and keep a constant space allowance.
- Give a checksum loop a constant step allowance or zero traffic.
- Give a decoder a constant step allowance independent of its output limit,
  or allow too little space for its local tables.

The example also checked that four wrong error messages failed the
test, ran native examples, and compared a linked report with saved rows.
PrintableBinary still exercises native tests and report comparison.
