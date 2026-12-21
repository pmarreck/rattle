# Relating the AArch64 stack routine to the metered MIR program

Started 2026-12-21 at 05:53:48 UTC from `dfb2d6c0b`. The initial estimate
was 10–20 minutes, including 3–6 for matching calls and frame sizes,
3–6 for the observation theorem, 2–5 for tests and 2–3 for review.
Exclude time waiting for the combined snapshot.

## Result

For this fixture, the 76-byte [AArch64 routine](../../../lab/arm64/shared.s)
and the [linked MIR program](../../../lab/determinism/runs/src/Fixture.antt)
agree exactly when their budgets are on the same side of the respective
cutoffs. The routine returns 42 on success. Its refusal value 256 lies
outside the u8 range and denotes the MIR outcome `aborted stack_overflow`.
The MIR event stream is empty in either case.

The [bridge proof](../../../lab/arm64/src/Bridge.antt) replays the calls
derived by [Execution.Capacity](../../../lab/determinism/runs/src/Capacity.antt).
The following table gives the entry word index relative to
`scalar_entry` and the additional live bytes charged on each entry.

| MIR function | A64 word | AArch64 bytes | Metered bytes |
| --- | ---: | ---: | ---: |
| main | 0 | 16 | 96 |
| twice | 10 | 16 | 112 |
| flip | 16 | 0 | 112 |

Each return restores both totals. The sequential calls to flip reuse
space, so the peaks are **32 bytes on ARM** and **320 metered bytes**.
The metered column follows this fixture's compiler frame policy. It is
not a general conversion between architectures.

## Theorems

* `calls` checks those two peaks and the history against the MIR call
  sequence. The [instruction evaluator](../../../lab/arm64/src/Stack.antt)
  records the actual destination word of each BL and the stack depth at
  every entry and return. The entry at word zero represents the original
  caller's invocation. For a funded call, `Full` compares the entire
  projected history and the returned value with decoded execution.
* `bridge` takes any two budgets paired by the cutoff decision. It
  supplies a final ARM state with stack restored and peak within budget.
  Using [Execution.Cutoff](../../../lab/determinism/runs/src/Cutoff.antt),
  it constructs an actual metered MIR path from the program entry to
  the matching outcome. Every halted metered path from that entry has
  this same outcome and no external events. The record also includes
  the upstream arguments excluding deadlock on a metered prefix and
  excluding a never-halting run under the stated fairness assumption.
* `necessary` proves the converse. If the decoded routine and a metered
  run agree on that observation, their budgets must be paired.
* `all_limits` gives one such pair for each natural MIR budget. Subtract
  288, the difference in the two peaks, then clamp to the unsigned
  64-bit register range. This preserves surplus bytes until saturation.
  MIR limits 319 and 320 correspond to ARM limits 31 and 32. Other
  pairs with the same decision also satisfy `bridge`.
* `startup` derives the paired allowance from the [amd64 startup
  calculation](../transport/launch.md). It compares observations even
  when amd64 refuses before calling main.

On refusal the ARM guard returns before allocating a frame. The metered
machine can instead exhaust its allowance partway through the calls.
The claim there concerns the final observation, without identifying
the failing instruction or requiring identical partial call histories.

## Evidence and limits

The [Nix check](../../../nix/arm64.nix) uses the same files as the runs
proof package, including the upstream linker and machine semantics.
The [driver](../../../lab/arm64/check) still compares the exact linked
bytes with the assembled text and proof words. In addition to the
[previous checks](stack.md), the driver changes the immediate 42 to 43
in an unexecuted copy of each linked binary and in the proof input.
Further proof mutations move the flip entry by one instruction, give it
an extra frame, shift the allowance by one byte or report the wrong
result. The tests require rejection at the named theorem in each case.

The [native harness](../../../lab/arm64/budget.c) checks 641 consecutive
metered limits against the ARM routine. These measurements complement
the proof over all limits. The native budget comes from the caller.
The routine cannot discover the OS stack limit. The decoded instructions,
ordinary A64 calling convention, ordinary accessible stack, upstream
MIR projection, metering policy, return-value interpretation, AnTT
extensions, loader and linked-byte comparison retain the assumptions
in [the stack test](stack.md). The ARM body is hand-written. This result
does not certify a general Rattle code generator or an ARM compiler.

## Focused checks on 2026-12-21 UTC

| Time | Evidence |
| --- | --- |
| 05:53:48–05:55:48 | Inspected the policy and added the instruction history. The existing 76-byte function was unchanged. |
| 05:55:48–05:57:15 | Wired the shared MIR package, added the direct machine import required by AnTT, and checked the trace, observation and converse theorems. |
| 05:57:15–05:58:40 | Added controls and the native sweep. Initial checks passed on AArch64 Linux in 8.823 s and macOS in 11.749 s. |
| 05:58:40–05:59:45 | Added the 64-bit representability proof and packaged progress results. Direct AnTT checked 70 declarations. |
| 05:59:58–06:00:07 | Linux AArch64 under hardware virtualization, 8.424 s. ELF entry at file offset 1364. |
| 05:59:59–06:00:11 | macOS Apple Silicon, 11.246 s. Mach-O entry at file offset 15928. |
| 05:57:54–06:00:25 | Linux x86-64 cross-assembled both targets and ran the proofs and all refusal controls in 149.370 s including source filtering. The final proof matched the derivation input. |

All three final focused builds admitted 70 Leaf declarations across six
modules with 121 dependency modules and 1,528 kernel items. Each rejected
11 proof mutations. Both native systems detected all three changed bytes
in separate scalar executable copies. The 257 original budget checks,
641 paired limits and both existing SIMD tests passed.

## Combined snapshot

The [paired proof](../transport/results.md) adds `both`. It checks the
serialized application and compares the decoded amd64 result with the
final ARM register observation for every metered budget. Replacing the
amd64 budget with the ARM allowance invalidates that theorem.

On December 21, 2026 UTC the integrated suite ran on AArch64 Linux
from 06:12:29 to 06:13:36 (66.790 s) and on Apple Silicon macOS from
06:12:30 to 06:13:45 (74.171 s). Each checked 71 Leaf declarations,
126 dependency modules, 1,616 kernel items and 12 refusal controls,
plus 297 Execution declarations and 24 refusals. Both builds on each
host passed the linked scalar and SIMD mutations, native budget sweeps,
two exhaustive byte-pair SIMD tests and the 49 overlap cases.
