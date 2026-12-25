# A Rattle compiler that can't fail in the usual ways

Owner, 2026-12-24: yes to proving the compiler itself, "and we can use our new proofs to make it even more bulletproof AND faster". It comes after `printable-binary`, which needs the same proofs on a far smaller program. Nothing here is built.

## Today (`rattle/docs/THREAT_MODEL_DETAILS.md`, "What the compiler's own proofs say")

- Proved, for nearly all of its crates: no undefined behavior, if each call of AnTT is safe. For the bytes of an executable made by a verdict: they follow from the MIR, under stated assumptions.
- Not proved: that it ends, that its stack and heap suffice, that it doesn't panic inside AnTT, that a build succeeds, and that source becomes the right MIR. Some wrong translations are known and listed there.
- AnTT is written in Rust. No Rattle proof covers it, and it has open soundness holes.

## Order

1. **Source to MIR.** A crash gives no program. A wrong translation can give a proved program that does something else than its source says. First: fix the listed cases, and fix the exact claim that ties source, MIR, the proofs a program rests on, and the executable. Then prove the translation in small fragments.
2. **It always ends with an answer,** where "gave up at limit N" is an answer. AnTT limits individual searches. We still need a proved bound on the whole compiler run, or a clean refusal.
3. **It never runs out of stack** ([the design](../stack/never_overflows.md)), with recursion, which the first version of that leaves out.
4. **Out of memory is a clean refusal** where the compiler notices it, and never a half-written file. It can't promise a message if the system kills it.
5. **AnTT, from the first day and beside step 1** (astra-rattle): a wrong premise in the checker reaches every later theorem. Close the known soundness holes. A second, independent checker for finished proofs would catch the rest better than a proof about the first one.

## Faster

Measure before promising. Proofs make code faster only where they remove work that is done today:

- Run-time checks that a proof makes needless. How much that saves has to be measured, with two builds that differ in nothing else. The compiler is written in Rattle, so many of its checks may be gone already. Count what is left first.
- The time of a proved build may lie mostly in AnTT's checking, and not in the compiler. Profile both, by retired instructions, for the standard library and for a small program.
