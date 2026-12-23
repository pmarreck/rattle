# Rattle

[![Mechatron Prime CI](https://img.shields.io/endpoint?url=https%3A%2F%2Fthelio-nixos.tail66c90.ts.net%2Fbadges%2Frattle.json&style=for-the-badge)](https://thelio-nixos.tail66c90.ts.net/mechatron-prime/) [![Show & Tell + Live antt.wasm](https://img.shields.io/badge/Show_%26_Tell-Live_antt.wasm_Playground-ffc600?style=for-the-badge&labelColor=0d1b2a)](https://pmarreck.github.io/rattle/)

## Goals of this fork

We aim for **100% formally proved determinism**, **compile-time CPU and memory complexity bounds**, and **verified ARM64 + x86-64 codegen (including SIMD)** on both Linux and macOS (Apple Silicon).
Read [why we are building this fork](INTENT.md) and how to challenge its claims.

### Why this fork takes a different path from breadth-first community forks

Some community forks optimize for commit volume and horizontal feature checklists — shipping unproved ARM64 backends, unproved full-stack UI/cloud frameworks, and imperative `python3` + Docker test harnesses while skipping compiler proofs in CI. That creates a fundamental **impedance mismatch** for a formally verified, deterministic compiler:

- **Proof depth over commit-count breadth**: Every guarantee in this fork must be mechanically proved down to target bytes and backed by tight positive + negative MFIC controls (including exact `N` vs `N-1` failure boundaries). Unproved paths stay closed rather than shipping `--unproved` bypasses.
- **Pure Nix flakes over Python + Docker**: You cannot credibly claim bit-exact deterministic compilation when your own build and test harness depends on ambient host Python, mutable `rustup` installs, and opaque Docker layers. Our entire toolchain, 5-stage fixed-point bootstrap, AnTT proof checker, and cross-architecture verification matrix live in one pure, content-addressed [flake.nix](flake.nix) across `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin` — zero Python, zero Docker.
- **Native `#![bounded]` and `cost { steps, mem_bytes, space }` complexity proofs**: Implemented directly in the Rattle compiler frontend (syntax with verified AnTT parser proofs, resolve, statements, and MIR cost extraction checked by AnTT with synthesized counterexamples), addressing upstream's stated weakness on resource bounds without runtime fuel/gas metering.
- **Formally proved cross-architecture SIMD & determinism**: Parametric AnTT proofs (`Rules.Simd`, `Arm64Codegen.Simd`, `X64Codegen.Simd`, `CrossArchSimd`) paired with verified x86-64 AVX2 (`CPUID`/`XGETBV` dispatch + scalar fallback) and ARM64 NEON + Apple M4 Max SME2 (`SVL=64`) emitters, validated on real silicon (`x86_64` Zen 2/Zen 4 and Apple M4 Max) including hardware retired-instruction counters.
- **Hardened proof & parser TCB**: Hardened AnTT link digests, step locking, axiom pinning, and macOS build-id/mmap fixes; all three Modulovalue parser bugs fixed with regression suites; `#1140` literal-pattern refusal and spec-vacuity gate; adversarial soundness audits at every milestone.

### Why go all the way to the hardware?

Imagine a program that compresses your backups. You want every byte back
when you restore a file. Even a damaged archive should never trick the
program into [reading private data from nearby memory](https://cwe.mitre.org/data/definitions/125).

**A proof can cover cases nobody thought to test.** You can state exactly
what the program must do and have a computer check the reasoning for every
input. But what if the compiler makes a mistake translating the program
into instructions? Rattle [checks that translation too](rattle/compiler/backend/refinement/README.md).
The proof reaches the actual bytes of the executable, using a model
of how the processor and operating system run them.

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

### Where the fork stands

Our [goal](PLAN.md#determinism-milestones) is to prove that the same inputs
and responses from the outside world always lead to the same outputs
and the same way of ending. So far we have [proofs for individual functions](docs/plan_context/domain/results.md)
and an [experimental filter](docs/experiments.md#opt-in-mir-restriction)
for Rattle's intermediate representation (MIR). We still need to prove
the guarantee for every program the filter accepts.

For example, [the checker proved two possible endings](docs/plan_context/domain/results.md#one-program-two-endings)
for a program that simply returns 42. It can return 42, or the machine
model can report a stack overflow before the first instruction of the
function body. Any stronger promise has to explain why there is enough
stack space.

For [one program with nested calls](docs/plan_context/transport/results.md),
we connected the compiler's serialized application to models of the
instructions in real binaries. The compiled amd64 functions need 320
bytes of stack allowance to return 42. A handwritten ARM64 version
needs 32. The proof covers every budget, including those too small
to finish. We also checked both cutoffs on hardware. The result relies
on a rule for granting stack space, accessible memory and a successful
launch. A general proof for the compiler remains open.

The operating system's stack limit alone can be misleading. In
[48 Linux launches with the same 24 KiB limit](docs/plan_context/transport/launch.md),
44 returned 42 and four trapped. Startup left different amounts of
space for the program. Accounting for the starting layout let us
predict every outcome.

The AnTT proof checker runs natively on [ARM64 Linux and macOS](docs/plan_context/arm/results.md).
The [first SIMD experiments](docs/plan_context/simd/results.md) process 16
bytes at once on ARM and up to 32 on x86-64. Rattle itself still targets
x86-64 Linux. We [check the linked bytes](docs/plan_context/metal/results.md)
of both Rattle XOR routines on amd64 and a [hand-written ARM routine](docs/plan_context/arm64/results.md)
on Linux and macOS. The ARM tests also exercise C intrinsics.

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

All fork additions, proofs, `#![bounded]` / `cost` frontend extensions, verified ARM64/x86-64/SIMD backends, Nix packaging, and hardening changes in this repository are Copyright 2026 Peter Marreck / Mecha LLC and licensed under **`AGPL-3.0-only`** (with commercial dual-licensing available) — see [FORK_LICENSE.md](FORK_LICENSE.md).
