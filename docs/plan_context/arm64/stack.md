# AArch64 stack budget for the shared scalar example

Estimate on 2026-12-20 at 22:43:29 UTC from `a9ccfc57d`. Allow 10–18
minutes including 2–4 for the ABI, 4–7 for instruction and stack checks,
2–4 for both native hosts and 2–3 for review. Exclude time waiting for the
combined suite.

## Entry contract

The [hand assembly](../../../lab/arm64/shared.s) implements the scalar
calculation in [shared.rt](../../../lab/determinism/mir/shared.rt). The
fixture declares the x86-64 Linux target. Its SHA-256 is checked so a
source change prompts review of the transcription. No ARM Rattle compiler
is involved.

The caller passes an unsigned byte count in X0. The result in W0 is a
32-bit integer, leaving 256 available for a refusal outside the u8 range.

| Byte budget | Result | Peak bytes below incoming SP | Instructions executed |
| --- | ---: | ---: | ---: |
| 0 through 31 | 256 | 0 | 4 |
| 32 or more | 42 | 32 | 20 |

The unsigned compare and branch precede the first stack write. On
success, main and twice each save X29 and X30 as a 16-byte pair. The two
calls from twice to flip run sequentially. Neither needs another frame.
The first toggles 42 to 43 and the second toggles it back to 42.

## Evidence and scope

[Stack.antt](../../../lab/arm64/src/Stack.antt) decodes all 19 static words.
It counts instruction indices, tracks the unsigned branch condition and
follows direct calls and saved return links. The frame list represents the
saved pairs. Each push updates the high-water mark. An unsupported word,
stack underflow or exhausted instruction limit fails evaluation.

* `bounded` proves for any budget that the function returns within 20
  instructions, respects the supplied limit, restores the caller's frame
  pointer, link and stack, and selects the stated result.
* `enough` and `short` give complete modeled outcomes. `agrees` relates
  both observed EOR inputs and the result on success to two evaluations of
  the [MIR flip body](../../../lab/determinism/domain/src/Entry.antt) in
  any Rattle context. This leaves the source translation and the overall
  MIR call and return semantics outside the theorem.
* The [driver](../../../lab/arm64/check) assembles ELF and Mach-O and
  compares the full 76 bytes of each text section to the proof words. On
  each native ARM host it also extracts the linked entry by symbol.
  Different executable copies lower the threshold to 31 at byte 1 and
  redirect the second call to a bare RET at byte 52. The extractor detects
  each isolated change without executing those copies. The same changes
  to the proof words fail at `one_short` and `at_limit`, respectively.
* The [C harness](../../../lab/arm64/budget.c) calls the entry directly
  and via a [probe](../../../lab/arm64/probe.s) for each budget from 0
  through 255 and for the largest 64-bit unsigned value. The probe
  measures incoming and restored SP, the SP sampled by flip in X10 and
  the caller's restored X29. It initializes X10 to the incoming SP for
  the short path. Only the last visit to flip is sampled. The instrumented
  depth corroborates the model, which checks every push. X1 remains
  untouched by this particular body and carries the sample buffer pointer
  across the call as a private convention.

The caller is responsible for supplying a truthful budget and a valid
stack. The guard does not discover the OS stack limit. The bound starts
at `scalar_entry` and excludes the harness, the probe's own 16-byte frame,
interrupts and signal handlers. The model assumes ordinary accessible
stack memory, 16-byte SP alignment, no address wrap, immutable instructions,
and valid unsigned return addresses. It abstracts saved pairs as frames
and the external FP and LR as opaque tokens. ABI assumptions follow
[AAPCS64](https://github.com/ARM-software/abi-aa/blob/main/aapcs64/aapcs64.rst)
and [Apple's arm64 rules](https://developer.apple.com/documentation/xcode/writing-arm64-code-for-apple-platforms).
The model, tools, loader and hardware have the same trust boundaries as
the [vector leaf](results.md). This test does not cover arm64e.

## Focused checks

Times are UTC on 2026-12-20. Each run used the pinned tools and two AnTT
jobs. Run the `arm64` check for the host system, or use `./test` on ARM.

| Time | Observation |
| --- | --- |
| 22:43:29–22:45:17 | Reviewed the ABI, added the assembly and probe, and confirmed the two LLVM assembler targets emit identical words. |
| 22:45:17–22:47:00 | Checked the instruction model and MIR agreement. The first version of the combined library had 48 declarations. |
| 22:47:00–22:48:49 | Connected the executable reader and controls. The first native Nix checks passed on Linux in 5.233 s and macOS in 7.301 s. |
| 22:48:49–22:49:50 | Added the uniform budget theorem and an independent native FP check. |
| 22:50:00–22:50:05 | Linux AArch64 under hardware virtualization, 4.591 s. ELF entry at file offset 1208. |
| 22:50:01–22:50:08 | Apple Silicon macOS, 7.237 s. Mach-O entry at file offset 16024. |
| 22:50:01–22:50:18 | Linux x86-64 cross-assembled both targets and checked the proof and all six refusal controls. |

The final focused runs admitted 49 declarations in five Leaf modules
including 19 in Stack, with 97 dependency modules and 1,255 kernel items.
Both native runs passed all 257 budget cases and the two linked scalar
mutation checks. The existing vector checks also passed.

Documentation and review ended at 22:51 UTC. The focused work took about
eight minutes, below the initial estimate with the checker already built.

## Combined checks

The first integration run caught a mutation failing for a missing
import. After correction, Linux passed in 31.396 seconds and macOS
in 37.454 seconds. Adding the theorem covering short budgets brought
the suites to 33.931 seconds and 38.125 seconds.

The final execution proof uses Rattle's crate linker. Isolated testing
exposed two missing inputs, the type checker project manifest and the
linker library's module index. After including both, the following
runs passed on December 20, 2026 UTC.

| Host | Start | Finish | Elapsed |
| --- | --- | --- | --- |
| Linux ARM64 VM | 23:12:05 | 23:12:40 | 35.330 s |
| Apple Silicon macOS | 23:12:06 | 23:12:46 | 39.984 s |

Both hosts checked 195 Execution declarations in 17 modules with 111
dependency modules. Both rejected all 14 deliberate changes in the
initial and forced checks. All stack, vector and existing proof checks
passed. Allow one minute per warm native suite plus 3–6 minutes for
setup and cleanup when the guest starts cold.
