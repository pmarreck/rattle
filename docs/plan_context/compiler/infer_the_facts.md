# Let Rattle find the facts that it asks for

Owner, 2026-12-24: "Is a future possible development direction to infer more of those facts from the code somehow instead of asking you or a human to provide them?" An idea by opus-rattle. Nothing here is built.

## Why this is safe

A guessed fact goes through the same check as a written one. A wrong guess is refused, and costs only time. So the part that guesses needs no proof and no trust, and it may be a search, a heuristic or an LLM.

One thing is never guessed: the promise itself (`requires`, `ensures`, `cost`). A tool that changes the promise until something passes proves the wrong thing. That goes for a missing `requires` too: show it to the author as a question.

## Today

- Straight-line code: a function that clamps a number is proved from its `ensures`, with no proof written (tried 2026-12-24, `core` and the default tactic only).
- A `for` over a slice needs no measure (`rattle/docs/REFERENCE.md`, "A loop").
- `while i < n { i += 1 }`: Rattle asks for an invariant and a measure. With `i ≤ n` and `n - i` the default tactic proves the rest.

## Steps, cheapest first

1. **Measures:** from the loop's test. `i < n` gives `n - i`, also with a step larger than 1.
2. **Bounds:** try `i ≤ n`, `start ≤ i`, `written ≤ room`, "this slice keeps its length". Drop the candidates that a turn breaks, and keep the rest (known as Houdini).
3. **"Done so far":** for an `ensures` that names a function over a list, try "result so far + the rest = the whole", as in the reference's example.
4. **An agent proposes the rest,** and gets the refused goal back.
5. Show what was found, so that it can be read and pinned in `proofs/`. A build mustn't depend on a search that may take another turn next time.

## First experiment

Take the loops of `pb3b`, the upstream zlib code in `rattle/examples/zlib` and the test programs. Count how many of their hand-written measures and invariants steps 1 and 2 would find. That says what it is worth before any of it goes into the compiler.

## First count, by reading only (2026-12-24, opus-rattle)

`pb3b` (evidence copy, `proofs/Invariants.antt`), 6 loops. Nothing was run: this is what a rule should be able to propose, and not what one did propose.

| Kind | Count | Where a guesser would find it |
|---|---|---|
| Measures of the form "end - counter" | 6 of 6 | the loop's test and its step |
| Bounds, and lengths that stay the same | 14 of 25 | the loop's test, assignments, and which slices are never resized |
| "The rest of the output is untouched" | 3 of 25 | where the loop writes |
| Bounds with a factor or an "or" | 4 of 25 | harder: which factor, which cases |
| What the output means so far | 4 of 25 | not in the code: from the `ensures` and `specs/` |

The two loops of `printable_binary` need measures over the streams, which no simple rule finds.

This file has 60 of the 1,021 lines in `pb3b`'s proof folder, so finding all of it would shorten the rest little: most lines are lemmas about what the output means. Ordinary loops gain the most.
