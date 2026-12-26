# Survey of the rattlelang fork

This survey covers [`rattlelang/rattle`](https://github.com/rattlelang/rattle) at `9dc1232af` and its [site](https://rattle-lang.ai/), as read on 2026-12-25. The initial survey used their source and documents. We subsequently ran selected tests in our fork.

It keeps to the core: the language, the compiler, the proofs and the core library. It merges small reviewed changes, credits their authors and says what it didn't run. It has work on neither proved limits for steps, memory or stack nor on determinism between processors, as far as its documents and a search show.

## Six issues we shared before bringing in these changes

We reproduced #100, #109 and #114 on the earlier compiler. The table describes the old behavior. We brought in the fixes below, including two commits for R89. For #109 the compiler can refuse a valid call when it cannot rule out another method.

| Their change | What goes wrong |
|---|---|
| [#100](https://github.com/rattlelang/rattle/pull/100) | A macro's `$name` in the pattern of a `let`, `λ` or `do` binds afresh and hides the macro's argument, so **a contract says less than it seems to**. What is proved is true, and may differ from what the author meant. First reported as [anthropics#376](https://github.com/anthropics/rattle/issues/376). |
| [#109](https://github.com/rattlelang/rattle/pull/109) | A call can pick another method than Rust does, reproduced on `&&str`. The verdict is still about the method that runs. First reported as [anthropics#1743](https://github.com/anthropics/rattle/issues/1743). |
| [#114](https://github.com/rattlelang/rattle/pull/114) | A foreign function's clause that compares a cell gets past the check if it stands between line comments with block comment marks. The axiom is still printed. |
| [#113](https://github.com/rattlelang/rattle/pull/113) | With `--define checked=take`, results of one compiler count for another one. |
| [#108](https://github.com/rattlelang/rattle/pull/108) | Shrinking a block to no bytes loses it, with an allocator that gives a real block for size 0. |
| [#79](https://github.com/rattlelang/rattle/pull/79), in part | A `mutual` block could give a fixity to an operator brought into scope from elsewhere (R89). |

## What we can tell it

The two mistakes in module comparison that we fixed on 2026-12-25 were in our own code for C116 and E280. Neither the original release nor the surveyed fork uses that comparison.

- Its #109 also refuses some calls where rustc goes on. A bound of the program that holds of `[u8]` alone is enough. astra-rattle found it, and we have a test for it.
- The advice `(**value).name()` in `tests/dialect/README.md` is a type error on an owned `Box<str>`, where `(*value).name()` works.
- Its README for versions says that the standard gives no order to versions that differ only in build metadata. The standard gives them equal precedence.
- Ours, for its open row C93: a host's sum longer than 32 bytes was cut to its last 32, and a reader could open the folder of a build step that was still running. Both have a fix and a test in our copy. The row stays open.

## Ideas worth taking, with credit

- **35 broken programs with 56 tempting wrong fixes**, and a script that takes only the body of a repair, so that nobody passes by weakening the promise. That is the fixed set that our plan for better error messages asks for. Its first trial: 35 of 35 repaired with the proof checker, 33 of 35 without. It says itself that this doesn't show that the checker helps.
- **A report of changes that weaken what is proved**: a removed `ensures`, an added `requires`, a new axiom, a removed test.
- **A course** for people who have never written a proof.
- **ARM64 instructions** encoded and decoded in Rattle, with proofs that the two agree with their specification and with each other ([#63](https://github.com/rattlelang/rattle/pull/63), open). Compared with Apple's assembler by tests. It has no code generator yet.
- **A build from nothing each week**, and the tests and proofs each night, in public.

It also has proved libraries for SHA-256, version numbers and JSON strings, and a ready-made proof checker for Apple Silicon.

## Changes we used and work still planned

We kept the original authors when importing changes.

1. We took #100, #109, #114, #113 and #108 by Rishi Jindal, and the two R89 commits by manelsen.
2. We took the libraries for SHA-256, versions and JSON strings (#80, Rishi Jindal). We reviewed the limits of their specifications below.
3. For AnTT we took the command-line fixes in [#86](https://github.com/rattlelang/rattle/pull/86) by Sazzadur Rahman, 404khai, Rishi Jindal and Artem MELNYK. Rishi Jindal also contributed the module filename checks (#93 and #97), the handling of control characters in headers (#103) and the changes to number and header checks in #98. We kept our number readers, added the number tests from #98 and adopted its header reader. We restored one check the import had lost. A file cannot state its format twice, even under two different keys.
4. We plan to take the 35 programs and 56 wrong fixes (#30, Rishi Jindal) and compare a LuaJIT implementation with the original results. We also plan to study the report of weakened promises (#95, from `rattle-foundation/rattle`).

Our [upstream discussion](https://github.com/rattlelang/rattle/issues/121) is separate from this survey.

## Licenses

We can take its code with its notices. Our additions are AGPL-3.0-only, so it can't take those under its own license.

## Their specifications against the standards

Read twice on 2026-12-25, by opus-rattle and by astra-rattle, who read first and compared later. Both agree with these definitions, in this scope. This is reading and arithmetic, and says nothing about proofs.

- **SHA-256** matches FIPS 180-4, sections 4.1.2, 4.2.2, 5.1.1, 5.2.1, 5.3.3 and 6.2.2, for byte strings shorter than 2^61 bytes. Each reader recalculated all 72 constants exactly. `finish` trusts its caller's total length.
- **JSON strings**: the escapes form Unicode characters and their UTF-8 rightly (RFC 8259, section 7, and RFC 3629). Other bytes from 128 on pass unchecked. It refuses escapes of lone surrogates, which the grammar admits.
- **Versions** match the syntax of sections 2, 9 and 10 of Semantic Versioning 2.0.0, with 64 bits for each number, and the order of section 11. `compare` adds an order by build metadata, where the standard demands equal precedence. A program that needs the standard's precedence needs another function.

Our copies of their READMEs say this.
