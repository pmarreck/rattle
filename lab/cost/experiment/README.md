# The PrintableBinary experiment

The easiest place to start is the last line of [limits](limits).
It proposes 183 steps for `roundtrip_byte`. The source promises 1,536.
The function has one argument and uses two helpers. In each row the
columns give the depth of calls below the function, its name and
identifier, the proposed count, the declared limit, visibility, number
of byte arguments and the helpers whose proofs to supply. Identifiers
are decimal strings because rounding one would change the lookup.

To inspect the extra proof statements, from the repository root run

```sh
luajit lab/cost/experiment/generate.lua lab/cost/experiment/limits | less
```

Read `Matches`, `Limits`, `all`, `fits` and `concrete`. For every function
listed, the generated statement includes the [result](../../../rattle/logic/statements/src/Budget/Result.antt)
for the proposed count, an inequality to the declared limit and direct
comparisons with the compiler's step and memory clauses. The memory
clause must be zero. The proof method starts each function on its own,
without generic arguments, for all argument values, result types and
initial worlds. It requires the specified functions and types in the
interpreter's tables, x86-64 and a positive type depth limit.

The code in the table comes from the compiler's own translation of
the source. The table itself is an example we assemble. The proof
checks that this example satisfies the lookup conditions. It gives no
evidence that those conditions hold for a particular linked executable.
The author could omit a function or replace this extra proof entirely.
The [compiler's own check](../../../docs/plan_context/cost/proving_the_count.md#how-the-compiler-asks-for-a-proof)
uses a separate table and generates its own obligations.

With the repository's compiler and the checked logic and core artifacts
used by the [codec tests](../../codec/printable_binary/check.sh), run

```sh
bash lab/cost/experiment/check
```

The script adds the experiment to the existing proof for the lab program,
including the comparison with all 256 entries of the published map. It
also asks the checker to refuse three changes. Try them one at a time.

* Put 182 in the proof for `roundtrip_byte`. The rule computes 183.
* Say its step clause is 1,537. The actual clause says 1,536.
* Change the identifier in the example table by one. The required
  function is missing at the original identifier.

A refusal of 182 means this proof didn't establish 182. It doesn't mean
that some input uses more than 182.
