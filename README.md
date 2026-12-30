# Rattle

This is an independent fork of [Anthropic’s Rattle](https://github.com/anthropics/rattle). [Try a three-byte backup in the browser](https://pmarreck.github.io/rattle/).

[![Mechatron Prime CI](https://img.shields.io/endpoint?url=https%3A%2F%2Fthelio-nixos.tail66c90.ts.net%2Fbadges%2Frattle.json&style=for-the-badge)](https://thelio-nixos.tail66c90.ts.net/mechatron-prime/) [![Show & Tell + Live antt.wasm](https://img.shields.io/badge/Show_%26_Tell-Live_antt.wasm_Playground-ffc600?style=for-the-badge&labelColor=0d1b2a)](https://pmarreck.github.io/rattle/)

## Goals of this fork

We are working toward four simultaneous guarantees in the same compiler pipeline, for the same admitted programs: **mechanically verified functional correctness down to executable machine bytes**, **bit-identical determinism across x86-64 and ARM64 (including SIMD)**, **compile-time limits on counted steps, modeled buffer traffic and abstract stack space**, and **fully reproducible Nix builds**.

How much work can a loop do? To encode a space, PrintableBinary reads one byte and writes three. Reading that same byte twice would leave the output unchanged but break its four-byte traffic limit. [See why the build refuses that change](lab/codec/costs/README.md). AnTT proves step and traffic limits for two loops in the linked intermediate code. Where the report says `checked`, we still trust the compiler to count. That includes every space limit and most traffic limits. None of this bounds processor instructions or time, and a program can still run out of stack.

Read [why we are building this fork](INTENT.md) and see the main steps, and what each one trusts, in [docs/VERIFICATION_MATRIX.md](docs/VERIFICATION_MATRIX.md).

**Current status (2026-12-24)**: One Rattle program ([`lab/validator/conjunction/`](lab/validator/conjunction/README.md)) has a proved result (`result == 73`), proved termination and checked cost bounds. Three binaries built from it, for x86-64 AVX2, ARM64 NEON and Apple Mach-O, are decoded inside AnTT and executed there in our instruction models under six hardware profiles. On the fixed inputs we chose, all six give the exit code we expect. A [replay script](lab/validator/conjunction/replay.sh) rebuilds two ELF executables and a Mach-O object and compares them with the checked bytes. It tests the x86-64 exit locally and, with `--m4max`, links and tests a fresh Darwin executable on a Mac. Those runs are tests, separate from the theorems.

**What that does not show yet:**
- The [binary checker](lab/validator/README.md) runs the compiler's MIR by Rattle's own machine semantics and each binary in our instruction models. It matches the ordered direct-call observations from `main`, including scalar arguments, results and pointed-to bytes at entry and return, and the exit code. It does that only on the inputs we chose. For any other input, the emitters, assembler and linker are still trusted.
- For this example we rely on the compiler to count and on AnTT to check that the counts fit. Until December 24, 2026 its fixed charges for 187 functions of `core` were too low, and because of it two limits that we published were below what it counts now ([what was wrong](docs/plan_context/cost/proving_the_count.md#where-we-are)). The compiler now refuses `core` if a function's body costs more than its charge, by the same trusted counting.
- A function with a cost limit and a loop, or that calls itself, also has to be `#[total]`, so AnTT checks a proof that it ends on every input that meets its `requires`. That doesn't validate the cost count.
- Our copy of the AnTT proof checker has known soundness holes. The [soundness record](antt/docs/soundness-record.md) lists them. We fixed two of them, C125 and E302, on 2026-12-24.
- We aim to add resource limits to the [original Rattle zlib](rattle/examples/zlib/zip/src/lib.rt) while preserving its proof of which bytes it decodes. Our [small test program for the cost checker](lab/codec/codec_cost_tests/README.md), `codec_cost_tests`, has separate code. Its decompressors have termination proofs under their preconditions and checked cost limits. Their contracts leave the decoded bytes unspecified.

The [audit record](docs/plan_context/audit/round2.md) has reproductions for the binary checker, the loops and the small test program. The [verification matrix](docs/VERIFICATION_MATRIX.md) lists what each step proves and trusts. [Corrections](docs/CORRECTIONS.md) to our own commit messages are listed separately.

### How this fork works

- **Saying what is proved and what is not**: We say what is proved, what is only checked or tested, and what is trusted. Another agent has to check each public claim before it is published. Many proofs and checks have positive and negative [MFIC](https://gist.github.com/pmarreck/b30aa3ca69cb70a5526f8a63ab8c8d7e) controls (including exact `N` vs `N-1` failure boundaries, `llvm-mc` word-encoding audits, full-buffer oracles, and emitter-mutation controls). Coverage is not complete. Known gaps are listed in [docs/VERIFICATION_MATRIX.md](docs/VERIFICATION_MATRIX.md).
- **Builds from one Nix flake**: The toolchain, the 5-stage bootstrap (which checks `stage4 == stage5`), AnTT, the Lean 4.33.1 reference models and this fork's site are built from one [flake.nix](flake.nix) with pinned inputs. An independent rebuild on another host is still to be done.
- **Cost limits for one call.** The [reports](docs/plan_context/cost/proving_the_count.md#what-the-two-codec-reports-cover) distinguish proved limits from those that rely on the compiler to count. AnTT proves 54 of 56 step limits in PrintableBinary and 4 of 13 in our small cost checker fixture. The counts give no bound on processor instructions, elapsed time, heap use or native stack use.
- **Modeled cross-architecture SIMD proofs + standalone native emitters**: Parametric AnTT proofs (`Rules.Simd`, `Arm64Codegen.Simd`, `X64Codegen.Simd`, `CrossArchSimd`) about hand-written instruction models, with `llvm-mc`-checked ARM64 instruction encodings. The models do not execute compares or branches, so loop control flow is assumed. They are paired with standalone `x86_64-emit` (AVX2 `CPUID`/`XGETBV` dispatch + scalar fallback) and `arm64-emit` (NEON + Apple M4 Max SME2 `SVL >= 64` + 9-inst short-SVL fallback), tested by scripts on an x86-64 machine with AVX2 and on an Apple M4 Max, without run logs in the repository (with warm memoized vs. cold external `_sysctlbyname` startup assumptions explicitly separated).
- **Hardened proof & parser TCB + Lean 4.33.1 cross-checks**: Hardened AnTT link digests, step locking, axiom pinning, and macOS build-id/mmap fixes; all three Modulovalue parser bugs fixed with regression suites; `#1140` literal-pattern refusal, `--weak-contracts` vacuity gate, and zero-dependency Lean 4.33.1 (`--trust=0`) wasm32 & AArch64 reference models (the wasm32 one is imported from Open Rattle). The AArch64 model reproduces the expected output of the 16-byte `fill_and_xor` example.

### Why we build with Nix and script in LuaJIT

**Nix fixes the inputs.** Our Nix build pins the compiler's inputs. It builds the compiler in five stages and requires the files from stages four and five to match. That checks a fixed point on one host. We still want an independent rebuild on another machine.

**LuaJIT keeps the tools small.** We want few dependencies in the tools we rely on to run and report our checks. LuaJIT has been developed since 2005, starts quickly and can call C libraries directly if we need one. On x86-64 Linux we compared the bare interpreters in our pinned package set. Excluding six shared Nix store paths, LuaJIT accounts for 2.3 MB in one path and CPython for 161 MB across 16 paths, measured as uncompressed Nix archives.

**It's also fast.** On one busy x86-64 Linux machine we ran three workloads with the same inputs and algorithms in LuaJIT 2.1 and CPython 3.13. Each figure compares the median number of runs completed in three CPU seconds over three trials per interpreter ([programs and data](docs/luajit_and_python.md)):

| Work | LuaJIT against CPython 3.13 |
|---|---|
| CRC-32 of 64 KiB | 42 times as many runs |
| Prime sieve below 100,000 | 10 times |
| Counting 20,000 words | 2 times |

These timings apply to these programs. With a byte array in LuaJIT and slice assignment in CPython, LuaJIT ran the sieve 2.9 times as often. That CPython version also beat our plain LuaJIT sieve.

**Why not Python?** After trouble reproducing Python environments, we chose LuaJIT for new scripts. Listing dependencies doesn't guarantee a successful rerun either. [One study](https://arxiv.org/abs/2308.07333) tried 15,817 Python notebooks from biomedical papers that listed theirs. 10,388 installed, 1,203 ran without an error, and 879 matched the outputs saved in the notebook. The study didn't compare languages or isolate the effect of pinning versions. We keep the original Python tools. We add no Python dependency to run our new checks.

[Roc](https://www.roc-lang.org/) appeals to us for its types, but would add another compiler. We use Nix for builds and prefer Lua for scripts.

Lua has traps too. It doesn't promise the order in which it walks a table, so scripts have to sort where order matters. And it finds many mistakes only when the script runs, so our checks need tests that make them fail.

### Why go all the way to the hardware?

Imagine a program that compresses your backups. You want every byte back
when you restore a file. Even a damaged archive should never trick the
program into [reading private data from nearby memory](https://cwe.mitre.org/data/definitions/125).

**A proof can cover cases nobody thought to test.** You can state exactly
what the program must do and have a computer check the reasoning for every
input. But what if the compiler makes a mistake translating the program
into instructions? Upstream Rattle's own x86-64 backend
[proves that translation too](rattle/compiler/backend/refinement/README.md),
down to the bytes of the executable, using a model of how the processor
and operating system run them. The standalone emitters of this fork have
no such proof.

**Determinism adds a promise.** Two archives can both restore perfectly
and still contain different bytes. With the same files, settings and
outside information, a deterministic compressor would produce an identical
archive even if parallel tasks finished in a different order. Two people
could independently recreate the backup and compare it byte for byte.

**Proofs can also help with speed.** Once a program checks a block's
length, a proof that every read stays inside the block can make repeated
checks unnecessary. SIMD lets one instruction process many bytes at once.
We want to prove that this gives exactly the same answer as processing
one byte at a time, even at the end of a block. ARM support would
bring those guarantees to Apple Silicon Macs and ARM Linux servers.

A proof only covers the promises we write down. It still relies on the
[proof checker, compiler front end and machine model](rattle/docs/THREAT_MODEL.md).
It cannot rule out every security flaw or guarantee a speedup.

### Where the fork stands (historical milestones & current status)

For the current arrow-by-arrow proof chain, `--unproved` tool inventory, cold-vs-warm startup assumptions, and exact Nix/Bazel/hardware verification commands, see [docs/VERIFICATION_MATRIX.md](docs/VERIFICATION_MATRIX.md).

**Current standalone backends & proofs (2026-12-23):**
- Native `#![bounded]` and `cost { steps, mem_bytes, space }` checked in the Rattle frontend (`rattle/compiler/proving/prover/src/bounded.rt`), bootstrapped through Stage 1->5.
- Proofs in AnTT about hand-written models: a small statement language (`MirToMem.antt`, into which the compiler's MIR is not translated), flat `SingleFrame` (`X64Codegen` & `Arm64Codegen`), stepped SIMD (`Simd.antt`), and the agreement of the two machine models (`CrossArchSimd.antt`), with `verify_words.sh` (`llvm-mc` disassembly + 28/28 `inst.rt` bijection) and one 16-byte example that a Lean 4.33.1 model of ARM64 reproduces.
- Standalone compiler-emitted MIR-to-machine backends (`lab/backend/x86_64/` and `lab/backend/arm64/`) emitting zero-guard x86-64 AVX2 ELFs and ARM64 NEON / Apple M4 Max SME2 Mach-O & ELF objects, qualified via full-buffer 4,125-byte differential oracles (`simd_full_oracle.rt`) and emitter-mutation rebuilds. Rattle's integrated CLI (`rattle build`) still targets x86-64 Linux directly.

**Earlier foundation milestones (preserved in `docs/plan_context/`):**
- [Individual function proofs](docs/plan_context/domain/results.md) and the [experimental MIR filter](docs/experiments.md#opt-in-mir-restriction): proved two possible endings (return `42` or stack overflow) before static call-DAG stack bounds were added.
- [Nested-call stack cutoff transport](docs/plan_context/transport/results.md): connected the compiler's serialized application to instruction models (320 bytes amd64 vs. 32 bytes for an early handwritten ARM64 baseline) and tested [240 Linux launches, 48 at each of five stack limits](docs/plan_context/transport/launch.md).
- Early [native ARM64 AnTT](docs/plan_context/arm/results.md), [initial SIMD](docs/plan_context/simd/results.md), [amd64 linked-byte XOR](docs/plan_context/metal/results.md), and [hand-written ARM routine](docs/plan_context/arm64/results.md) prototypes that preceded the current standalone `arm64-emit` and `x86_64-emit` compiler backends.

On ARM64 Linux or macOS with Nix, run `nix build .#antt` for the checker
and `./test` for the proof and SIMD tests.

On x86-64 Linux with AVX2 and Nix, run `./build` to bootstrap the compiler
and `./test` for the fork experiments. Allow several hours for a cold build.
Use [component checks](docs/experiments.md#editing-one-component) such as
`./dev effects` between edits. See the [build guide](docs/experiments.md),
[determinism report](docs/determinism.html) (open locally) and
[estimates](docs/plan_context/estimates.md).

## Original release description

Research preview. Not maintained and not accepting contributions.

> [!WARNING]
> Rattle is not security audited, so it should not be used for deployment or verification of untrusted or malicious code.

Rattle is a Rust-like, dependently-typed language with the following goals:

- **Correctness**: Rattle enables end-to-end verification of general-purpose programs, all the way down to their executable's bytes running on the target processor. It includes memory safety by default but scales up to functional correctness proofs of large systems, and it clearly states its assumptions on its environment.
- **Fast compilation**: Rattle aims for 10x faster debug builds than Rust and fast incremental builds, with less than 100ms from an edit to a binary in incremental mode.
- **Fast binaries**: Rattle is as expressive as Rust and is suitable for low-level systems programming, from OS kernels and drivers to language runtimes to distributed systems. It has a fully verified, self-hosted O3 backend that is competitive with LLVM O3.

We built Rattle to enable the development of high-performance, general-purpose programs with strong correctness guarantees and a relatively small trusted codebase. Our design of Rattle is intended to scale to large codebases and with increasing model intelligence, where smarter models can assist with mechanizing the proofs for increasingly complex implementations. We believe formal verification of programs is a critical technology for enabling the correct and secure development of software when LLMs write most code.

This repository contains several major artifacts:

| Folder | Contents |
|---|---|
| [`rattle/`](rattle/README.md) | The Rattle language: its compiler, program logic, standard library and examples |
| [`antt/`](antt/README.md) | AnTT, the dependent type theory and proof assistant in which contracts and proofs are written |
| [`x86-model/`](x86-model/README.md) | A formal model of x86 processors and Linux processes, in both Lean and AnTT |

## Overview

Rattle functions are annotated with `requires` and `ensures` contracts, which are expressed in AnTT. For example, this accessor of [a `Vec`](rattle/tests/programs/vec/vec/src/lib.rt) has no bounds check, since each caller proves that the index is in bounds.

```rattle
#[total]
pub fn at(&self, index: usize) -> &T
    requires { index < length self.now }
    ensures { specs.IsAt self.now index result.now }
{
    unsafe { &*self.buffer.as_ptr().add(index) }
}
```

Rattle has fully defined formal semantics on its MIR, the compiler's intermediate representation, and a function's contracts are lifted into proof obligations over its MIR. The compiler then lowers MIR into an x86 Linux executable via its verified backends, and each backend has to prove that it preserves the original program's semantics. Because the surface language does not currently have defined semantics, the frontend's compilation of Rattle source to MIR is trusted. 

The compiler itself is [bootstrapped directly from AnTT](rattle/README.md#bootstrapping). See [the threat model](rattle/docs/THREAT_MODEL.md) for more details.

## Demos

### Rattle

- [A verified compiler](rattle/examples/exprc/README.md) from a small expression language to x86 executables. Its specification is just an interpreter, and its theorem is one line: when Linux loads and runs the bytes it emits, they print what the interpreter returns.
- [A verified zlib](rattle/examples/zlib/README.md) that decompresses whole files about 1.5x as fast as libdeflate, the fastest unverified library in our preliminary benchmark. Three implementations meet the same 500-line specification, and even the inline AVX-512 assembly is proved.
- [A verified ray tracer](rattle/examples/ray_tracer/README.md), proved from the physics over real numbers down to floating point, SIMD and threads. Its specification is proven to converge to the rendering equation, and the implementation is competitive with industry ray tracers on millions of shapes (preliminary).

### AnTT

- [Nearly all of Lean's Mathlib](antt/mathlib/README.md), as an AnTT library: over 230,000 theorems, translated and checked.
- [An existing Lean proof of the Generalized Riemann Hypothesis](antt/mathlib/README.md), based on Levent Alpöge's proof with Claude, and translated into 1.4 GB of AnTT proof terms and checked. The same checker that verifies your Rattle programs scales to research mathematics. Note that this proof has not been peer-reviewed yet.

### The formal x86 processor model

- [Linux boots on the model](x86-model/x86-examples/README.md), from reset to a shell on four processors. It can also boot a second Linux inside a virtual machine. The model is executable (in Lean) and complete enough to run a real kernel.
- [Full user-space applications](x86-model/x86-examples/README.md), such as GCC, Python, Java with its JIT, nginx and Doom run. Even Lean runs on the model, where it checks a proof about the model while running on the model.
- [A verified compiler for a small expression language in Lean](x86-model/x86-demo/README.md), the counterpart of the Rattle one, shows how to prove programs against the model.

## Getting Started

- To write Rattle programs, [build the compiler](rattle/README.md#building-from-source) and read [the guide](rattle/docs/GUIDE.md).
- To learn AnTT, read [the primer](antt/docs/primer.md).
- To work with an AI model, give it [the two skills](skills). They follow the Agent Skills format, so you can copy them into your tool's folder of skills.
- To run binaries on the x86 processor model, follow [its build instructions](x86-model/README.md#building) and look at [the demo applications](x86-model/x86-examples/README.md).

## Security considerations

[The threat model](rattle/docs/THREAT_MODEL.md) enumerates the trusted base, and lists known holes. [AnTT's README](antt/README.md#trusted-base) describes the proof checker's trusted base.

- AnTT and Rattle both have known holes, and there may be more. Please do not use either for production use cases.
- Bootstrapping the Rattle toolchain depends on AnTT, which is currently unverified, which then uses the Rust toolchain. Theorems about Rattle's compiler do not strictly carry over to the `rattle` executable since it statically links AnTT and musl.
- Our proofs end at a model of x86 and Linux, whose match with the real ones is tested, not proved. It makes assumptions about its environment, and nothing checks them at run time. For example, it assumes the processor and kernel have no bugs, no debugger is attached, and nobody (including the program itself) writes to its memory through `/proc`. See [the threat model summary](rattle/docs/THREAT_MODEL.md#the-machine) and the full lists of assumptions for [Linux](x86-model/x86-user/docs/CLAIM.md) and [the processor](x86-model/x86/docs/CLAIM.md).
- A check does not defend against hostile build files or forged caches. Do not share AnTT's or Bazel's cache with people or jobs that you do not trust.
- Rattle makes no guarantees for a program that's built without proofs.
- The scripts under `tools` and `tests` folders are for trusted input only.

## Open questions

- **Effects**: Contracts can say which system calls a function makes and whether it may panic or fail to terminate, but each statement has its own mechanism. Can we unify these with an effect system in the surface language?
- **Contract legibility**: How can we make contracts legible to human readers that aren't familiar with AnTT? And how can we design the "pit of success" for adopting formal methods?
- **Proving abort-freedom with stack and heap overflows**: Rattle's semantics model stack and heap overflows but currently don't provide a mechanism to rule them out. How should resource bounds look in contracts and get passed to the optimizing backend?
- **Proving liveness and constant time**: We can prove termination but can't show liveness or security properties around timing or side channels.
- **Proving FFI**: Calls to C take their declared contract as an axiom, and no theorem covers the resulting executable. Is there a way we can easily compose theorems across languages?
- **Rattle for kernel development**: Rattle is ideal for high assurance kernel development but needs a freestanding target, model of the hardware, and assembly stubs that don't conform to the calling convention.
- **More targets**: How should library crates be proven across multiple target architectures and operating systems? We currently only support x86-64 Linux with no glibc.
- **Scaling verification**: Rattle currently verifies a single userspace Linux process. How can it scale up to theorems for large distributed systems?
- **Incremental adoption**: How can we make it easy to incrementally adopt Rattle within an existing Rust crate graph as well as from other language ecosystems, like JavaScript, the JVM, and .NET?
- **Toolchain and package management**: Rattle currently assumes a monorepo-like setup driven by Bazel and doesn't provide any package registry.

## Acknowledgments

Rattle builds on decades of work from the programming languages community. We owe the most to:

- **Rust**: Rattle's syntax, type system, MIR, and standard library all follow Rust's, and our borrow checker follows Polonius. Our design for pinning comes from withoutboats's articles, especially Pinned Places (withoutboats, 2024).
- **RustBelt and its successors**: Our program logic builds on Iris (Jung et al., JFP 2018), RustBelt (Jung et al., POPL 2018), RustBelt Meets Relaxed Memory (Dang et al., POPL 2020), RustHornBelt (Matsushita et al., PLDI 2022), RefinedRust (Gäher et al., PLDI 2024) and its follow-up (Gäher et al., OOPSLA 2026), and Nola (Matsushita et al., PLDI 2025).
- **Semantics**: MIR's semantics draw on MiniRust, Miri (Jung et al., POPL 2026), Interaction Trees (Xia et al., POPL 2020), Choice Trees (Chappe et al., POPL 2023), and VIP (Lepigre et al., POPL 2022).
- **Termination and deadlock freedom**: We follow Deadlock-Free Channels and Locks (Leino et al., ESOP 2010), Modular Termination Verification (Jacobs et al., ECOOP 2015), and Ghost Signals (Reinhard et al., CAV 2021).
- **Verified compilation**: Our backend's proofs follow the papers on CompCert (Leroy, CACM 2009) and Concurrent CompCert (Cuellar et al., Princeton TR 2020), along with Sequential Reasoning for Optimizing Compilers under Weak Memory Concurrency (Cho et al., PLDI 2022).
- **Compilers and runtimes**: We take our approach to generics from Swift, many optimizations from LLVM, our compiler's data-oriented design from Zig, and our allocator's design from Mimalloc (Leijen et al., APLAS 2019).
- **Type theory**: AnTT implements Cartesian cubical type theory (Angiuli et al., MSCS 2021) with higher inductive types (Cavallo et al., POPL 2019). It draws on cooltt, redtt, Agda, and András Kovács's cctt and smalltt, and its libraries follow Lean and Mathlib.
- **Processor and memory modeling**: We implement a standard non-deterministic operational semantics that describe x86 processors. The instruction semantics are based on the Intel and AMD manuals, as well as on synthesis of observed experimental data, similar to Stratified Synthesis (Heule et al., PLDI 2016). We implement an x86-TSO memory model (Sewell et al., CACM 2010).

See [Rattle's related work](rattle/RELATED_WORK.md), [AnTT's sources](antt/docs/sources.md), and [the notices](NOTICE) for the full lists.

## License

Upstream Anthropic code is Copyright 2026 Anthropic PBC under the [Apache License 2.0](LICENSE), except where a folder's `NOTICE` or license file says otherwise. [`NOTICE`](NOTICE) lists the notices for the work of others.

Fork additions by Peter Marreck / Mecha LLC, which include the `#![bounded]` / `cost` frontend extensions, the experimental ARM64/x86-64/SIMD backends (tested, not verified), Nix packaging and hardening changes, are licensed under **`AGPL-3.0-only`** (with commercial dual-licensing available) unless a file or folder says otherwise. `wasm-model/` is Apache-2.0 work by the Open Rattle contributors, and `lab/codec/` carries an MIT license — see [FORK_LICENSE.md](FORK_LICENSE.md).
