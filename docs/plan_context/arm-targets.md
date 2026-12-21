# Two native ARM targets

See the [native results](arm/results.md), [ARM steps](arm/PLAN.md),
[compiler-emitted AArch64 backend](arm64/compiler.md) and
[SIMD evidence](simd/results.md) for both operating systems.

The first milestone is a standalone AnTT checker on both systems.
Use the same source revision, dependency lock and positive and negative
proof fixtures on each. Confirm the kernel and executable architecture,
check with two independent proof caches, and compare accepted declarations
and expected failures. Record unavailable native extensions separately.
A cross-build alone leaves runtime behavior untested.

| Target | Required evidence |
| --- | --- |
| Apple Silicon macOS | A native arm64 Mach-O checker and successful proof and refusal runs on macOS |
| AArch64 Linux | An AArch64 ELF checker and the same tests under an ARM Linux kernel, including a hardware-virtualized guest if available |

Keep Darwin and Linux target assumptions separate. For Apple Silicon,
audit use of platform register x18, frame records, stack argument layout
and variadic calls against [Apple's ABI](https://developer.apple.com/documentation/xcode/writing-arm64-code-for-apple-platforms).
Check page sizes at runtime. Consider pointer authentication separately
for arm64e, and keep optional Apple-specific instructions out of the
portable baseline. Use the operating system's feature information for
optional code paths, with a tested fallback. See
[Apple's feature queries](https://developer.apple.com/documentation/kernel/1387446-sysctlbyname/determining_instruction_set_characteristics)
and [Linux arm64 capabilities](https://docs.kernel.org/arch/arm64/elf_hwcaps.html).
Record the guest's actual features independently of the hardware host.

The [Nixpkgs manual](https://nixos.org/manual/nixpkgs/stable/#sec-darwin-builder)
describes Linux builders on macOS. Check the project's pinned builder
before selecting a VM. Avoid installing credentials or changing shared
builder settings when a project-local guest is sufficient.

## First estimate

The ARM worktree started on 2026-12-20 at 12:40 UTC. The parent plan
allocates six agent work hours initially, one for pins, one for platform
review, two for guest setup and two for checks and review. For elapsed
time, allow 0.5–1.5 hours
for toolchain pins, 0.5–3 for runtime and ABI review, 1–4 for the guest,
and 2–7.5 for builds, tests and review across both hosts. Revisit the
4–16 hour elapsed forecast after the first native proof and again after
guest execution. Record any time spent waiting for a builder separately.

Later work needs separate Linux and macOS calling conventions, object
formats, linking, startup and OS interfaces. Validate emitted scalar code
before self-hosting or attempting machine proofs. The [earlier ARM
estimates](estimates.md#arm-with-one-agent) assume Linux alone. Re-estimate
the Darwin portion after the first native checker, then after the first
executable and a cross-function call on each target.
