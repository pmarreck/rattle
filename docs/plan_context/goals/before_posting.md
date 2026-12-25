# Before we post this project anywhere

Owner, 2026-12-24: a post on a site like Hacker News with a fault in it would be very bad. So nothing is posted until every line here holds, and a reviewer who didn't write the claims has confirmed each one.

## The programs

1. `printable-binary` and zlib with gzip are each proved as whole programs: they write the right bytes, they can't run forever under the stated assumptions, they stay within a stated limit on counted steps and memory traffic, and they never run out of stack ([how](../stack/never_overflows.md)).
2. The counting behind the limits is proved. Until then no text calls a limit proved. A step is our own unit, counted on the compiler's MIR. So no text says "CPU limit", and nothing about instructions or time, unless a proof ties steps to the machine code (owner, 2026-12-24: "be accurate then").
3. Both pass the existing test suites of the programs they replace, on Linux x86-64 and on an Apple Silicon Mac.
   The owner decided on 2026-12-24 that end to end includes ARM64: AnTT has to check a theorem that ties the machine code of both programs, on the Mac too, to their source for every input. Testing it isn't enough.
4. A measurement shows the speed against the existing programs, and a build with checks kept shows what dropping them is worth.

## The evidence

5. One command, `./test`, runs every check, with the compiler's own tests, on a clean machine. An independent machine has built the same output from the published commit.
6. Every open soundness hole that could affect our claims is listed beside them.
7. A stranger has followed the README from nothing and reached the same result.

## The words

8. The first paragraph says what is Anthropic's (the Rattle language, AnTT, the verified x86-64 backend) and what is ours.
9. There is no comparison with famous theorems, and no "first", "only" or "zero bugs" without a source that supports it.
10. "Proved" always says what is proved, about which code, and what is trusted.
11. A reviewer has tried to refute every sentence of the post and of the page that it links to.

## Before any push (owner, 2026-12-24, 21:06)

"I really don't feel comfortable publishing without a full pass across the board and a new thing that we can deliver and show to people which is as correct as we can get it."

- Every test that runs by default passes on one frozen version: `./test`, all Bazel tests of the compiler and its libraries, and the proof checker's own tests. A failure of ours is fixed, and not listed. Three of the checker's tests that are skipped by default fail, and they fail in the original project too ([details](../checker/skipped_tests.md)).
- There is something new to show: `printable-binary`, with its stack, steps and memory proved for the whole program.

**Split (owner, 21:32: "Agree on split"):** the fixes are published once every test passes on one frozen version. Only the announcement waits for the finished `printable-binary`.
