# Survey of Open Rattle

What the community fork [`openrattleorg/rattle`](https://github.com/openrattleorg/rattle) (Apache-2.0) did between 2026-12-21 and 2026-12-24, and what we want from it. Most of its commits are about packages, web services, Windows and release tooling, which are outside our goals. Code that we take keeps its license notice and names its source.

## Holes that we share

Its [soundness record](https://github.com/openrattleorg/rattle/blob/main/antt/docs/soundness-record.md) is a later copy of our `antt/docs/soundness-record.md`. These rows are open in our copy and fixed there:

| Row | What goes wrong | Kind |
|---|---|---|
| C125 | Old checked parts that can't be moved away stay beside new ones, and a later check accepts the mix | False statement accepted |
| E291 | A path that AnTT can't read is taken as written, so another library's folder can stand in for it | False statement accepted |
| E302 | A block named `«package»` gives its meaning to a library's operator | Wrong meaning |
| R89 | An operator's chain reads by another fixity inside a named block | Wrong meaning |

We confirmed C125 by reading our earlier code and reproduced E302 with Open Rattle’s test. We fixed both on Dec 24. Their tests for E291 passed here, but our [soundness record](../../antt/docs/soundness-record.md) still lists cases involving deep paths, many links, permissions and modules that do not parse. For R89 our build rejects the fixity declaration in a `mutual` block below the import. The case above the import remains open.

[Upstream issue 281](https://github.com/anthropics/rattle/issues/281) reports an unproved, out-of-range cast, such as `65536 as u16`, that gives another value in inlined code. Plain Rattle requires the value to fit, so a proof would refuse that cast. The reporter wrote on 2026-12-22 that they could not reproduce it on in-range inputs or in the Rust dialect. We haven't reproduced it either.

## Ideas worth taking

- **Replay of real hardware.** Its [ARM64 model](https://github.com/openrattleorg/rattle/tree/main/arm64-model) records cases of the instructions that it supports on a real processor and compares the states, in Lean and in AnTT. By its own account the status register FPSR is left out. It also plants a wrong rule, which the comparison has to find. Our instruction models have only a small oracle, and two audits found instructions that they get wrong.
- **A program fuzzer for the compiler**, such as its `rattle-smith`.
- **An ablation test for each proof.** Remove a clause or a line, and require some proof to fail.
- **A guide to what a contract leaves out**, with a worked case of a `requires` that hides a wrong answer. It fits our own rule on empty contracts.

## Not for us

Its ARM64 and WebAssembly back ends are not proved, by its own account. Our aim is machine code that is tied to its MIR by a proof.
