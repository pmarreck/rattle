# Why we are building this fork of Rattle

The worst time to find out that a backup program lost a byte is when
you need the backup. By then the original might be gone. A million
successful tests offer little comfort if yours was the file nobody
thought to try.

We want the person who depends on that byte to be able to ask for a
guarantee, and another person to be able to check it independently.
**The guarantee should survive compilation, optimization, parallel
execution and the last instruction that writes the answer.**

## What we want to be able to promise

For a lossless codec, write down the format independently. Prove that
decoding what we encoded gives back every byte. Say what should happen
on malformed input, too. A file that claims to contain a million bytes
and ends after ten should never persuade the decoder to read someone
else's memory.

Now give two machines the same file. Both compressors could preserve
every byte and still produce different archives because one worker
finished first. If we also prove determinism, people can independently
recreate the archive and compare it byte for byte. A disagreement
becomes evidence that something changed. The same principle matters
when replaying a failure or checking a scientific result.

Our goal is **100% formally proved determinism for the programs we admit**.
Hold the declared inputs and the outside world's replies fixed. Every
allowed execution must agree on observable events, their order and how
the program ends. Account explicitly for faults, exhausted resources
and runs that never finish. A theorem about two successful returns
alone says nothing about whether either run can succeed.

## Trouble belongs before the program runs

[Elm](https://guide.elm-lang.org/error_handling/) lets web developers
describe failure in a type. A form can return either a valid age or a
reason the input was rejected, and the compiler checks that the code
handles both cases. We want the same habit in native programs. Before a
program ships, we want types and proofs to show that it meets its
specification, finishes when it promises to, and has enough memory and
stack or can refuse work safely.

A disk can fill up and a file can arrive damaged. The programmer should
say in advance what happens then. When the compiler can't verify that
promise, its message should explain which check failed and what might
fix it.

That is our goal. Today a Rattle function can still panic or run forever
unless its contract rules that out. Even a verified program can stop
when it runs out of resources, including stack or heap space.

## Why take the proof all the way to the metal?

People run executables. We want to follow the promise through the
compiler to the bytes that the processor fetches, and explain exactly
what we assume about that processor and its operating system.

Speed matters here. If a proof establishes that every access stays
within a block, we can avoid checking the same bound for every byte.
SIMD can process many bytes at once. The faster path has to earn the
same guarantee as the simplest one, including the final partial block.
Measure what it saves. A wide instruction alone tells us little about
the speed of a program.

The targets are amd64 Linux and ARM64 Linux and macOS, including Apple
Silicon. For optional instructions, prove when a machine can use them
and why the fallback agrees. Distinguish Apple's own extensions from
standard ARM features present on Apple chips. When the hardware or its
documentation leaves a question open, keep the uncertainty visible.

## To every contributor, human or AI

**Try to make the claim fail.** A program can contain the instruction
we wanted and still compute the wrong answer. In our first 16-byte XOR
experiment, changing one byte turned the second XOR into OR. The
instruction check still passed. The program caught the error. That
one byte taught us more about our test than another successful run.

Read the promise before writing the proof. Keep an independent reference
implementation. Inspect the actual binary. Change a result, a branch,
a call target or an instruction and show which check catches it. Preserve
the counterexample so the next person or model can reproduce the finding.
If the proof cannot cover a behavior, exclude it from deterministic
execution or prove why the choice cannot affect the observation.

A proof of the wrong promise can pass every check. Review the specification
and the [trusted assumptions](rattle/docs/THREAT_MODEL.md) as carefully
as the code. Keep proof, testing, performance measurements and reproducible
builds distinct. Say where the evidence stops.

This is a research fork. Preserve the [upstream release](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
and its notices. Use trusted examples in the experimental runners.
There is no production or upstream deployment target. The
[roadmap](PLAN.md) and [proof criteria](docs/plan_context/soundness.md)
separate what we can demonstrate today from what we intend to prove.
