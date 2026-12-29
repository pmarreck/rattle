# Can the browser run the same Linux executable?

## Why live Rattle proofs in the browser are deferred

On December 28, 2026 we put the full edit, prove, compile and run
workflow on hold, including the Blink experiment. The main obstacle
is how much a visitor would have to download before checking even a
small program that uses the core library.

We measured the two core files from a local build of tree
`d62203e4`. We compressed each separately with Zstandard 1.5.7
at level 3.

| File | Original bytes | Compressed bytes |
| --- | ---: | ---: |
| `core.contracts` | 518,032,919 | 62,752,471 |
| `core.theorem` | 881,078,669 | 109,708,884 |
| Both | 1,399,111,588 | 172,461,355 |

The theorem step for a five-line example needed the contracts, and the
verdict step needed the theorem. A smaller download may be possible.
We have yet to measure stronger compression or extract just the parts
of the library a small program needs.

A private port of the compiler's AnTT interface to `wasm32-wasip1`
passed 173 of 176 tests in Wasmtime. Two tests needed threads and one
tried to run `mkfifo`. These tests exercised the interface in isolation.
We did not connect the compiler to it or run the tests in a browser.

The port continued without a file lock when WASI reported that locking
was unsupported. Two instances sharing a directory would lose that
protection. We also raised the term store's initial sizing limit from
128 MiB to 1 GiB and the address space estimate used to size the
kernel's literal table from 256 MiB to 512 MiB. Two large tests then
passed. Peak memory after those changes is unknown.

The existing AnTT playground stays available. Exploring examples that
already have proofs need not require the core download. That idea is
still open for a decision. The [Wasm backend](wasm.md) is a separate
project.

## What to try if the browser experiment resumes

Start with current upstream Blink. Pin its Git revision and source hash
in the flake for the experiment. We have tried native Blink on Linux.
The browser comparison is still open. No emulator is selected.

## A first native check on 2026-12-28

We built [upstream Blink](https://github.com/jart/blink/tree/5d4016be77e8b9284dbf0e73e46b07d3a0484624)
with `./configure --disable-jit` and used `blink -m` so the interpreter
handled guest memory translation. We ran the same earlier Rattle
[`cat`](../../../rattle/tests/programs/cat/src/main.rt) executable on
amd64 Linux and in Blink. Its SHA-256 was
`ba81ad48646e243bb6ae3655d46ead153eefb3381e969db2b43f7eed4635f84f`.

The inputs were the program's own 1,347 source bytes and eight byte
sequences of lengths 0, 1, 255, 256, 4,095, 4,096, 4,097 and 65,536.
Byte number `i`, counting from zero, was `i % 256`. Every run returned
zero and copied its input exactly. This checks those cases on native
Blink. The browser port, speed and instruction coverage remain open.

The [Rattle target](../../../rattle/docs/THREAT_MODEL.md#L33) assumes
x86-64-v3. To show someone the very file they could download, keep its
bytes unchanged. Compare the hash of the bytes loaded with the hash of
the independently verified artifact. The browser and emulator are trusted
for the demonstration. A matching hash checks file identity. It cannot
tell us whether the emulator executes the file correctly.

### A proof check exposed a difference

On the same upstream revision, we ran native Linux AnTT under Blink
with the JIT on and off. We asked whether negating a Boolean twice
returns the original value. We then changed twice to once. On an AMD
processor, `antt check --no-cache -j 1` accepted the first proof and
rejected the second. Under Blink, both checks stopped at the same
[internal assertion](../../../antt/kernels/judge/src/term.rs#L619).

A small register test showed why copying bytes had missed a problem.
With a zero input, [Blink](https://github.com/jart/blink/blob/5d4016be77e8b9284dbf0e73e46b07d3a0484624/blink/machine.c#L1075-L1105)
wrote zero to the destination of `BSF` and `BSR`. The processor we
tested left the destination unchanged. Both set the zero flag. Changing
only those two operations in a local build to preserve the destination
on zero input restored both AnTT results in both modes. This checks
two examples. It leaves the rest of the emulator to be tested.

## Two different uses of 64 bits

The guest needs an x86-64 instruction set. The emulator can hold a 64-bit
guest address and translate it to a smaller offset for the pages currently
in use. [Memory64](https://github.com/WebAssembly/memory64/blob/main/proposals/memory64/Overview.md)
lets the emulator itself index Wasm memory with 64 bits. Try it if the
port needs 64-bit pointers or more than 4 GiB in one linear memory.
Changing that index width alone adds no x86 instructions.

## Candidates

- [v86](https://github.com/copy/v86#readme) lists the missing 64-bit CPU
  extensions. That rules out the current version for this executable.
- [Blink](https://github.com/jart/blink#readme) (ISC) emulates Linux
  user programs and lists AVX2. [robalb’s separate x86-64 playground](https://github.com/robalb/x86-64-playground#readme)
  (ISC) runs uploaded ELF executables using a Wasm port. Its
  [pinned Blink fork](https://github.com/robalb/blink/tree/2a8d1161bc1d921ee2d4132ef811a44c39f81867) says it lacks AVX2.
  Check the actual instructions and system calls in each program against
  the exact version under test.
- For a whole Linux guest, [container2wasm](https://github.com/container2wasm/container2wasm#readme)
  (Apache-2.0) offers Bochs for x86-64 containers. [QEMU Wasm](https://github.com/ktock/qemu-wasm#readme)
  describes its browser port as experimental. Include the guest image
  in download and startup measurements.

Start privately with a small Rattle executable and then PrintableBinary.
Run identical inputs on hardware and in each candidate. Compare every
output byte and the exit status. Record browser versions, peak memory
and time until the visitor can interact. Compare Wasm32 and Wasm64
before requiring either. Require Wasm64 only if the benefits justify
limiting browser support. Keep native performance measurements separate.
The [Wasm backend](wasm.md) is a separate project. The publication hold
in [PLAN](../../../PLAN.md) still applies.

## What a v86 fork could reuse

Include a fork in the comparison. v86 already runs in a browser. Its
[code generator](https://github.com/copy/v86/blob/master/docs/how-it-works.md)
uses a shared instruction table to generate both decoders and tests.
That is worth keeping. Check new cases against real hardware too. A
mistake in the table could otherwise affect both sides of a test.

The [register layout](https://github.com/copy/v86/blob/master/src/rust/cpu/global_pointers.rs)
stores the instruction pointer in 32 bits, and the [Wasm code generator](https://github.com/copy/v86/blob/master/src/rust/codegen.rs)
loads it that way. Estimate the work for long mode, register and address
widths, instruction decoding, paging and the Linux interface. Separate
the work to run one Linux process from the work to boot a 64-bit guest
kernel. Check the cost of maintaining the fork too.

First try a small test that places different values at two addresses
exactly 4 GiB apart. Read both and compare the results with hardware.
This catches an emulator that drops the high address bits. Test the
interpreter and generated Wasm separately. Add features as the actual
executables require them, and keep the existing 32-bit tests passing.

The v86 register helpers index eight general registers and eight XMM
registers. For comparison, [Blink's CPU state](https://github.com/jart/blink/blob/5d4016be77e8b9284dbf0e73e46b07d3a0484624/blink/machine.h#L349-L404)
has sixteen 64-bit general registers and stores both halves of sixteen
256-bit vector registers. A v86 fork targeting x86-64-v3 would need
AVX and AVX2 support. Its [address translation](https://github.com/copy/v86/blob/master/src/rust/codegen.rs#L596-L612)
also uses a 32-bit shift to find the guest page. The maintainer
[described 64-bit support as a major project](https://github.com/copy/v86/issues/133).

## If Blink can run the whole demonstration

Use [AnTT compiled directly to Wasm](../../../site/js/boot.js#L14)
for proof checks wherever possible. The [compiler](../../../rattle/compiler/antt-facade/BUILD.bazel)
also calls AnTT internally. Test whether it can pass its proof
obligations and dependencies to that same checker, or whether the
compiler itself should run as Wasm. Check that the verdict covers
the exact build. A compile with `--unproved` cannot fill in for this.

Show the current stage while it runs. Show completed modules or goals
when the tool reports them. Give the visitor a way to cancel. A timeout,
a checker crash and a rejected proof need distinct messages. Never show
a proof as complete while the checker is still working. Blink's
[native JIT](https://github.com/jart/blink/blob/5d4016be77e8b9284dbf0e73e46b07d3a0484624/README.md#L740-L743)
targets x86-64 and Arm64. Measure the browser separately.

Let a visitor edit source, check a proof, compile and run the resulting
amd64 file, all in the browser. Start with a small example. Change one
bound so the proof fails. The page must clear the earlier success and
identify the failing step. Restore the bound and verify that the bytes
passed to Blink are the ones the new build produced. Identify which
tools ran locally, what they checked, any imported results and what
the visitor still has to trust. Measure the peak memory and work of
checking and compiling separately from running the program.

Offer the same task in another language. Run both amd64 executables
on identical inputs under the same Blink version and options. Check
outputs and exit status before comparing performance. For compression,
decode both streams and compare the bytes and compression ratios.
Separate startup from steady use, alternate execution order, repeat
runs and show the spread. Report browser elapsed time as the visitor's
experience. If we can count guest instructions, label them as guest
instructions. Link the independent native CPU time and hardware counter
measurements before drawing conclusions about native speed.

On every page that uses Blink, put [Blink by jart](https://github.com/jart/blink)
in the footer. Include Blink's [license notice](https://github.com/jart/blink/blob/5d4016be77e8b9284dbf0e73e46b07d3a0484624/LICENSE)
with distributed copies. Credit any other port we use too.
