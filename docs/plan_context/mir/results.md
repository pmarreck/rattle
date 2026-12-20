# Restricted return determinism

## Scope

For a trusted, well-typed program, observe the byte returned by the
designated main function on normal completion. Compare calls at equal
scalar argument values. Ignore timing, memory use, runtime setup and
resource exhaustion. This experiment cannot establish termination,
absence of traps, compiler correctness or a theorem about every
execution. It adds an opt-in admission test. The proof-enabled glyph
pilot remains a separate check.

The [filter](../../../rattle/compiler/cli/verified/src/back.rt) decodes
one MirFile into the entry ID, units, limits and hints. Check those
units in memory before giving them to baseline code generation. Exclude
optimizer hints and assembly. Use the trusted frontend with core and one
application, with no extra privileged library. Treat arbitrary serialized
MIR as untrusted and outside this experiment.

Check the static closure of direct calls, including both sides of each
conditional. Start at main. Accept only scalar signatures and scalar local accesses,
ordinary entry, explicit copies and constants, selected integer and
Boolean operators and acyclic direct calls. Reject unknown callees,
recursive cycles, indirect calls, generics, storage, pointer use,
intrinsics, floating point, ChooseBits, loops, coroutine entry and
unrecognized statements. A conservative rejection can exclude a
function that would in fact return deterministically.

## Timing

Original work allowances are in the [plan](PLAN.md). Measurements use
EST and include waiting where indicated.

| Step | Estimate | Started | Finished | Revision |
| --- | ---: | --- | --- | --- |
| Inventory and observation | 2 h | Dec 19 22:43:24 | Dec 19 22:45:36 | 2m12s to choose the boundary with the earlier source survey. Allow 5–20 min with similar prior work. |
| Direct calls and controls | 3 h | Dec 19 22:46:15 | Dec 19 22:57:47 | 11m32s through the first six live tests, overlapping the adapter. Allow 15–40 min to add a similarly small rule set and controls with the interfaces ready. |
| Typed integration | 3 h | Dec 19 22:47:05 | Dec 19 23:01:07 | 14m02s through a typed choice refusal and baseline controls. Allow 15–45 min for similar work on the same frontend. |
| Final validation | 2 h | Dec 19 22:59:52 | Dec 19 23:28:36 | 28m44s from launching isolated validation through full acceptance. Allow 25–45 min when the compiler and interfaces are ready. |

The whole milestone ran from 22:43:24 to 23:28:36 EST on December 19,
2026, **45m12s elapsed** against the initial 12–36 hour forecast. The
final `./test` took 27m08s (35m07s user and 7m08s system). It included
the immutable MIR check and a fresh 59-action pilot with both failing
controls. Step intervals overlap. They are wall times and do not measure
agent effort separately. Reusing the typed stream filter avoided the
one to three full compiler bootstraps budgeted in the original estimate.

## What runs

Use the [command example](../../experiments.md#opt-in-mir-restriction)
or run `./dev mir`. The [build script](../../../lab/determinism/mir/build)
adds one module to a disposable copy of the upstream stream filter.
It verifies both insertion points. The driver first generates MIR with
the upstream frontend. The inserted check runs after decoding and before
backend construction. No executable is written on policy refusal. The
driver is explicitly unproved. It neither changes the ordinary compiler
nor inherits the upstream filter's proof.

The [rule](../../../lab/determinism/mir/restrict.rt) uses the compiler's
statement iterator to visit nested bodies. A stack distinguishes active
functions from finished ones so that repeated calls to one helper are
allowed. Every reachable function must resolve uniquely. Calls with
type arguments or witnesses are rejected. The filter permits copies,
scalar constants, complement, bitwise AND, OR and XOR, ordinary equality
and ordering comparisons, assignments, conditionals, blocks, exits and
returns. It relies on the trusted frontend for the types and validity of
these operations. General arithmetic, even deterministic addition, is
outside this first allowlist.

The first run refused a pure entry point because Rattle reserves
unused pointer slots. The rule now validates each referenced local,
including call destinations, using the parameters followed by the
declared variables. An unused slot does not influence a result.
The policy still rejects actual pointer access, storage and indirect
calls. Dynamic dispatch and resource failures remain out of scope.

## Evidence

| Trusted case | Expected observation |
| --- | --- |
| Two calls to an XOR helper | Executable returns 42 |
| Scalar conditional | Executable returns 13 |
| Two mutually recursive functions with a returning base case | Refuse the back edge to left |
| A loop reached by a helper in an untaken branch | Refuse spin |
| Function pointer passed as a value | Refuse pointer construction |
| Missing main | Refuse unresolved entry |
| Mutating a local through a reference | Refuse the storage statement |
| Generic identity | Refuse a generic call |
| Choosing float bits inside a private test copy of core | Refuse ChooseBits |
| Optimizing backend requested on the same MIR | Refuse the generator |

The test inserts a main function in a temporary core source tree to
access the private intrinsic. No privilege is added to ordinary inputs.
This control exercises an actual choice instruction even though the
particular operand has a predictable value. The rule forbids the operation
itself. Every refusal must have exit status 1, the expected diagnostic
and zero stdout bytes.

## Rebuild scope

The first provision of 189 dependency crates took 8m44s including Nix
evaluation with the compiler ready. The [dependency build](../../../nix/mir.nix)
exports objects and interfaces. The [filter](../../../nix/restriction.nix)
compiles one crate and relinks when the rule changes. Corpus-only edits
leave both targets alone. The initial six live cases took 2m19s including
relinking. Repeatedly translating core for independent inputs accounts
for much of that cost. A compiled policy check still does a linear
search over the available function definitions for each newly reached
ID. This is a small-program experiment.

The expanded live test took 3m15s, with 2m37s user and 35s system CPU.
The isolated Nix check passed the same ten cases and executed an
additional program through the installed wrapper. I also tested that
wrapper directly on the shared-helper and nested-loop examples at
23:06–23:07 EST. The executable returned 42. The rejection named
`app::spin` and wrote no executable bytes.

## Possible next experiment

After the first filter, try resolving one direct generic identity over
a concrete byte. Keep trait calls, drops and dynamic dispatch closed.
Allow 30–60 minutes for substitution and the permitted shape, 20–45
minutes to add recursive and effectful generic counterexamples, then
25–45 minutes for isolated and complete checks. Revisit the larger
crate scenario above after observing the first substitution that
depends on a witness. These times assume the current compiler and
cached interfaces. They exclude any soundness proof.
