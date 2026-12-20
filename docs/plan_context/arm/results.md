# Standalone AnTT on ARM64

Run the checker from a clean checkout on either ARM64 host with Nix flakes.

```sh
nix build --no-update-lock-file --max-jobs 1 --cores 2 .#antt
./test
```

The executable is `result/bin/antt`. On ARM, `./test` runs the standalone
proof check, the [MIR proofs](../domain/results.md) and the native SIMD probe.
It forces fresh runs even on Nix cache hits.
Run it twice to guarantee two fresh runs on a warm store. Each invocation
of the [proof harness](../../../lab/proofs/check) creates its own working
tree and cache directory and passes `--no-cache` to every check. The
`nat` extension is enabled by the [project file](../../../lab/proofs/antt-project.json).
The complete Rattle compiler suite, MIR filter and machine runner still
require x86-64 Linux.

## Scope and inputs

The [ARM derivation](../../../nix/arm.nix) uses the release's Cargo
workspace, profile, mimalloc allocator with `no_thp` and lock checksums.
Cargo uses two workers and frozen vendored dependencies. The compiler is
Rust 1.99.0-nightly, revision `d453bdd8f`, from the
[2026-08-15 manifest](https://static.rust-lang.org/dist/2026-08-15/channel-rust-nightly.toml).
The x86 Rattle bootstrap uses its own allocator substitution. The two
checker builds share source code and proof fixtures, with different
allocators and host tools. Artifact reuse remains input-addressed.

| Property | macos-arm64 | linux-arm64 |
| --- | --- | --- |
| System | macOS 27.2.1, Darwin 27.2.0 | NixOS, Linux 6.18.33 |
| Nix system | aarch64-darwin | aarch64-linux |
| Rust target | aarch64-apple-darwin | aarch64-unknown-linux-musl |
| Page size | 16,384 bytes | 4,096 bytes |
| Execution | Apple M4 Max | Same CPU under QEMU with Hypervisor.framework acceleration required |

The guest used the `darwin.linux-builder` VM from the flake's Nixpkgs
revision `331800de5053`. It had two vCPUs, 12 GiB of RAM, an isolated
disk, loopback-only SSH and a read-only CA bundle from that pin. The
launch used `accel=hvf` and `-cpu host` with no software emulation fallback.
No persistent builder or credentials were installed. The Linux Nix daemon
reported sandboxing enabled. The macOS daemon reported it disabled.

## ABI and instruction selection

The checker uses Rust and the target's C compiler for mimalloc. Its
workspace has no hand-written ARM assembly. Leave register allocation,
frame records, stack arguments and variadic calls to those compilers.
A future backend must follow [Apple's calling convention](https://developer.apple.com/documentation/xcode/writing-arm64-code-for-apple-platforms),
including reserved x18, frame chains through x29 and the rules for
variadic arguments. The Mac target is ordinary arm64. This exercise
does not qualify arm64e or any custom calling convention.

* On macOS the target defaults reported by `rustc --print cfg` include
  NEON, LSE, SHA2 and pointer authentication features. The host also
  reported SME and SME2 through `sysctl`. The build requests neither
  extension and never sets `target-cpu=native`.
* On Linux the target defaults reported NEON, outlined atomics and
  static CRT linkage. The guest's CPU flags included ASIMD, atomics
  and SHA2. The host's SME and SME2 flags were absent in the guest.
  Linux uses the GNU toolchain for build scripts and a musl compiler
  and linker for the checker and its allocator.
* The [SHA acceleration hook](../../../antt/crates/antt-appendvec/src/sha_ni.rs)
  declines the x86 path on both targets. This exercises the portable
  implementation even on a CPU with SHA instructions. Before adding an
  optional fast path, check the OS-visible capability with
  [Apple feature queries](https://developer.apple.com/documentation/kernel/1387446-sysctlbyname/determining_instruction_set_characteristics)
  or [Linux HWCAP](https://docs.kernel.org/arch/arm64/elf_hwcaps.html),
  and test agreement with the portable implementation with the feature
  enabled and forced off.
* [AppendVec](../../../antt/crates/antt-appendvec/src/reserve.rs),
  [values](../../../antt/crates/antt-values/src/raw.rs) and
  [judge](../../../antt/kernels/judge/src/raw.rs) query the system page
  size. The latter two select portable Unix behavior on Darwin for
  Linux-specific mapping and memory advice. The process-level request
  to disable transparent huge pages is Linux-only. The
  [artifact cache](../../../antt/crates/antt-elab/src/artifact.rs)
  needs an ELF build ID from `/proc/self/exe` for reuse between processes.
  This path is unavailable on macOS.

## Native SIMD trial

The [C test](../../../lab/simd/arm/check.c) and
[NEON function](../../../lab/simd/arm/neon.c) pass fixed-size arrays
by address. Each array has exactly 16 bytes. In lane i, the two inputs
are a + 17i and b + 29i modulo 256. With a and b independently ranging
from 0 through 255, each lane sees every byte pair. The test covers
65,536 vectors, a subset of the possible combinations across lanes.

The test compiles the scalar code separately with
`-O0 -mgeneral-regs-only`. It computes the expected byte by taking
the union of set bits and clearing the intersection. It compares
both the scalar XOR and the optimized intrinsic result with that
oracle. Selecting the portable path exercises it on both hosts.
The native path requires a positive `hw.optional.neon` value on macOS
or `HWCAP_ASIMD` from the Linux auxiliary vector. The test fails when
the required native path cannot run. This does not qualify either
OS on processors lacking NEON.

The [Nix check](../../../nix/arm-simd.nix) inspects the compiled vector
object with LLVM on Darwin and GNU objdump on Linux. Both ran without
a mismatch. A separate changed-input control flipped the low bit in
lane 7 of the right input for a = b = 0. Only lane 7 disagreed.
A development substitution of OR for XOR failed on the first vector
on each OS, before the instruction check.

| Object | Instruction word | Disassembly |
| --- | --- | --- |
| Apple Silicon Mach-O | `6e201c20` | `eor.16b v0, v1, v0` |
| Linux AArch64 ELF | `6e3e1ffe` | `eor v30.16b, v31.16b, v30.16b` |

These tests exercise native C compilers and real instructions. They
establish neither a Rattle SIMD lowering nor a machine proof. No speed
comparison was made. A later lowering should check all 16 lane equations,
emit and decode the instruction under each ABI, and connect the register
and memory effects to MIR semantics.

## Trial log

The first estimate for both checker targets was [4–16 elapsed
hours](../arm-targets.md#first-estimate), with six agent hours for pins,
review, guest setup and checks. The SIMD trial added a separate estimate
of 30 minutes. Times below are UTC on 2026-12-20. Activities overlap.
The base was r9-361099. The worktree fast-forwarded to r10-fc13a6 for
a documentation change before final checks. Flake evaluation from the
checkout and both native builds used the same checker and proof derivations.

| Event | UTC | Notes |
| --- | --- | --- |
| Start | 12:40:00 | Host inventory. Neither ARM check existed. |
| Pinned VM package | 12:41:47–12:43:00 | 73 s for substitution and launcher build |
| Linux guest online | 12:44:16 | Verified HTTPS with the pinned CA bundle by 12:45:04 |
| Linux native build and proof | 12:45:20–12:54:29 | Cargo took 7m47s within 9m09s including setup and proofs |
| First Darwin attempt | 12:45:25–12:54:30 | Built Mach-O. The format assertion expected a different word order. |
| SIMD work started | 12:52:00 | Added test, independent oracle and controls |
| SIMD controls and inspection | 12:53:30–12:54:40 | OR refused on both. XOR executed on both. |
| Linux ARM64 complete checks | 12:54:51–12:54:56 | Two invocations including fresh proof and SIMD checks |

The first Darwin attempt also revealed a missing LLVM library lookup
path in the pinned nightly's `rust-objcopy`. A symlink within the
toolchain now supplies its bundled dylib at the expected location and
the toolchain build explicitly checks that the utility starts.

The corrected Darwin build took 8m51s in Cargo and passed its first
proof at 13:03:32. Changing the package during that build made the
forced second check select an unrealized derivation, which Nix rejected.
Only the final checks below count toward qualification. Keep the source
fixed until both Nix invocations in `./test` finish.

An initial static Linux build retained references to the vendored
crates through Rust panic locations. The final derivation remaps that
prefix and forbids a Nix reference to the vendor directory on both
platforms. This tests a store dependency, without qualifying a
redistributable binary or reproducible machine code.

## Revisions after the first proof runs

Both hosts reached native proof execution within 24 minutes of starting,
including the VM and the Darwin toolchain correction. The original
4–16 hour range allowed for porting a runtime. Existing platform checks
in the sources handled the tested examples. The initial Linux run
included 9m09s for fetching, building and checking. After both
development runs, estimate 8–15 minutes per native checker rebuild
with host tools ready. Allow 5–15 minutes to provision another similar
guest if all VM dependencies can be substituted. Estimate 1–5 minutes
for two warm ARM checks, including inspecting the evidence. These
numbers exclude the x86 regression suite and time spent waiting for
access. They cannot calibrate ARM code generation or verification.

For one more host SIMD operation with a clear scalar specification and
the same tooling, allow 10–30 minutes for the implementation, controls,
disassembly and both native checks. The first operation shared its
infrastructure work with the native checker. Neither timing includes
proof of an instruction's semantics.

## Final qualification

Each host built the checker from the same filtered source, then ran
`./test` twice. The Nix system names and derivation identities agreed
with `nix flake check --no-update-lock-file --all-systems --no-build`
in the Git checkout. The native builders received snapshots limited
to the Nix configuration, checker sources, test scripts and fixtures.

| Target | Package build UTC | Cargo | First test | Second test | Finished UTC |
| --- | --- | ---: | ---: | ---: | --- |
| Linux ARM64 | 12:57:11–13:04:48 | 7m35s | 4.535s | 2.213s | 13:04:54 |
| macOS ARM64 | 13:03:33–13:11:58 | 8m22s | 5.661s | 3.735s | 13:12:07 |

The two ARM results took **32m07s** from the start, including shared
work, the VM and the SIMD addition. Builds overlapped. Neither target
had a separate remote queue for its final local invocation. The Mac
test time includes Nix evaluation and the two checks. The first test
on each host realized a new proof derivation and then rechecked it.
The second rechecked the realized derivation.

Both platforms admitted **60 declarations** across five modules
(Table 21, Codec 12, Bridge 21, Lib 0 and Schedule 6), with no holes
or rejections. Both elaborated all 47 dependency modules. The native
`nat` extension answered in checks of 655 kernel items. The lost-update
case and duplicate-glyph case each returned status 1 with the expected
diagnostic. The SIMD tests passed on both hosts. These fixtures do not
exercise the full upstream AnTT suite or prove checker soundness.

* The Linux executable is a static, little-endian AArch64 ELF. It had
  no Nix store references and no embedded store path. Its SHA-256 was
  `46f02986be17d6465b084442b539595eb76e27d7aebe8ce31eb93a1dd0089e59`.
* The macOS executable is an arm64 Mach-O with a macOS 14.0 minimum
  recorded by the linker, built with SDK 14.4. Only macOS 27.2.1 was
  exercised. Keep the Nix output intact. In addition to the system
  libSystem, it loads libiconv from the Nix store. Its SHA-256 was
  `c27dc628b4f5e17956d442384ced3b961629b921124c4194f2307e75ecb05721`.

The final x86-64 Linux `./test` ran **12:58:04–13:22:06 UTC**
(24m01.661s). It passed the fresh verdict build, program execution,
changed-input and damaged-table controls, and the remaining regression
checks. It reused the existing compiler. An earlier run was interrupted
when the SIMD work changed the suite inputs. The complete run used the
final code. Total elapsed time to acceptance was **42m06s**.

## Integrated MIR checks

After the initial ARM commit `c8feaf291`, the ARM test entry point
also gained the [domain suite](../domain/results.md). Both systems
ran the expanded `./test` twice, starting at 13:24:38 UTC on December 20,
2026. Linux finished at 13:24:50 (7.827s then 4.657s). macOS finished
at 13:24:55 (10.497s then 6.032s).

Both admitted the same 40 additional declarations in five modules and
elaborated the same 92 dependencies. The native extensions answered in
checks of 1,181 kernel items. Both refused the wrong scalar result,
substituted OR and exchanged lanes. The original 60 declarations,
two refusals and native NEON checks also passed on each system. The
explicit amd64 context in the example theorems models the same machine
on all three hosts.
