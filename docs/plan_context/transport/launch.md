# How much stack does the launch leave?

The same Linux stack limit produced three different outcomes in the same
[amd64 executable](../runs/results.md#what-changed-after-inspecting-the-compiler-input).
With a 24 KiB limit we saw a trap during startup, a trap in an application
function, and a normal return of 42. A deterministic contract needs to
account for where the process starts within the available stack.

## From entry registers to an application budget

[Startup](../../../lab/determinism/runs/src/Startup.antt) checks five
fixed instruction sequences from the ELF and proves the following
arithmetic. The unit throughout is bytes.

1. Call the initial stack pointer SP. The startup code scans strings
   and adds 9,216 to the address just past the last one it scans. It
   rounds down to a multiple of 4,096 and saves that address in RBP.
   Write **gap** for RBP minus SP. This includes variable padding.
2. Call the size in R12 on the final attempt, rounded down to a multiple
   of 4,096, **S**. The runtime can cap the size or reduce it after a
   failed mapping probe. S need not be the requested stack limit.
3. At relative offset 503 in the text section, the runtime subtracts S
   from RBP. It adds 4,096 and 4,112 to get the eventual threshold R15.
   The unsigned comparison allows entry only if there are another 16
   bytes. The startup check therefore requires S ≥ gap + 8,224.
4. On entry, the application budget equals S − gap − 8,208. The
   [decoded program](results.md) needs 320. The exact success condition
   in this model is **S ≥ gap + 8,528**. Equality suffices.

If the distance from SP to the end of the scanned strings is bounded
by B, including all intervening space, `guarantee` proves that
**S ≥ B + 17,744** suffices for every alignment. For example, a bound
of 8,192 would make 28 KiB sufficient after rounding. Establishing B
for a real loader and proving that the mapping succeeds are still open.

A budget measures reservations. The return address and saved frame
pointer can be written before a failing guard. Theorem `extra` bounds
the deepest application write by the budget plus 16. The bound is tight
at a budget of 96, where the deepest write is 112. The threshold is
logical. The harness provides accessible backing below it.

[Bridge.startup](../../../lab/arm64/src/Bridge.antt) uses the resulting
budget, saturating at zero, to pair the amd64 observation with an ARM
allowance. An early refusal, a later trap and the ARM failure token all
map to stack overflow. The ARM routine accepts a caller-supplied limit.
This theorem makes no assumption that an ARM process uses Linux amd64
startup code.

## Measurements on the original ELF

On December 21, 2026, an initial system-call trace gave one return and
two traps at 20 KiB, and two returns and one trap at 24 KiB. All three
traps occurred before the mapping probe. This motivated a separate
experiment with register observations. The table covers only that
second experiment.

| Linux soft limit | Before main | Application trap | Exit 42 |
| ---: | ---: | ---: | ---: |
| 16 KiB | 48 | 0 | 0 |
| 20 KiB | 29 | 0 | 19 |
| 24 KiB | 2 | 2 | 44 |
| 28 KiB | 0 | 0 | 48 |
| 32 KiB | 0 | 0 | 48 |

A parent traced its own child at syscall stops. Each child set the
soft limit, then executed the same unmodified file with the same
single argument and empty environment. At the return from getrlimit
(text offset 478), the observer read RBP, RSP, the returned size and
the cap in R14. All returned sizes equaled the requested size and were
within the cap. It predicted the result before the mapping probe.
The observer checked for the probe at offset 573, the trap after INT3
at 769 or exit_group at 760, and the actual terminating signal or exit
status. On success it also compared RSP − R15 with the prediction.
All 240 predictions matched. Measured gaps ranged from 8,768 to
16,880 bytes. The two application traps had gaps 16,304 and 16,208,
leaving 64 and 160 bytes respectively. These counts are observations,
with no claim about a distribution or a maximum.

To see the possible endings, first build the trusted fixture with the
[example commands](../../experiments.md#opt-in-mir-restriction). In that
same shell on amd64 Linux with strace and prlimit, try the following.
The subshell sets the core size limit to zero. A system crash handler may still record traps.

```sh
(
  ulimit -c 0
  for kib in 16 20 24 28 32; do
    status=0
    env -i "$(command -v strace)" -i -qq -e trace=getrlimit,rt_sigprocmask,exit_group \
      "$(command -v prlimit)" --stack="$((kib * 1024)):" -- "$work/example" || status=$?
    printf '%s KiB returned status %s\n' "$kib" "$status"
  done
)
```

Status 133 denotes SIGTRAP here. Look for the mapping probe
(`rt_sigprocmask` with an invalid operation) after getrlimit to see
whether the launch cleared the first check. This quick trace shows
syscalls and signals only. It does not capture the register measurements
used in the table. The executable path itself contributes to the layout.

## Repeatable checks and limits

Run `./dev runs` and `./dev mir` with current launchers or use `./test`.
The [test harness](../../../lab/determinism/mir/stack) checks 109 bytes
against the ELF including the call and exit sequence. It detects changes
to the guard and call target. Ten fixed input pairs exercise the startup
calculation, including the two measured application traps, the exact
cutoff, page rounding, and refusal before the call. The tests run copied
blocks at their original relative distances, replacing the probe and
setup with jumps and giving early and in-function failures distinct
statuses. The live sampling frequencies are never test expectations.

This is an arithmetic model checked alongside the instruction encodings
and native probes. It assumes the scan succeeded, a final selection,
successful setup on the accepted path, ordinary nonwrapping addresses,
accessible backing, and the process conditions in the [paired proof](results.md).
The proof does not execute the Linux loader, model the probe loop and
signals, or prove a whole-process memory or time bound.

## Agent time

December 21, 2026 EST. The original 2-hour investigation allowed 30–60
minutes each for entry and exit. Only the stack-related subset is covered.
Some intervals overlap with full acceptance of the paired proof.

| Work | Estimate | Measured interval | Elapsed |
| --- | ---: | --- | ---: |
| Inspect runtime and first launches | Part of investigation | 01:12:21–01:13:05 | 44s |
| Prove guard arithmetic | 5–15 min | 01:13:42–01:16:32 | 2m50s |
| Native blocks and seven initial cases | 5–15 min | 01:16:32–01:16:53 | 21s |
| Initial controls | 5–10 min | 01:16:53–01:18:15 | 1m22s |
| Measure actual gaps and outcomes | 3–8 min, revised during tracing | 01:17:35–01:21:32 | 3m57s |
| Bound initial span | 5–10 min | 01:19:18–01:19:30 | 12s |
| Pair observations and check wrong gap | 5–10 min | 01:19:30–01:21:40 | About 2m10s including other work |
| Tight write bound and ten cases | Added during review | 01:21:50–01:22:16 | About 26s |
| Uncached Execution and 30 refusals | Included | 01:22:16–01:23:37 | 78.288s for the proof check |

Next, allow 10–25 minutes to specify a loader input bound, 15–40
minutes to prove the scan on that layout, then 15–40 minutes to model
the probe loop and changes of selected size. Reassess after the first
layout witness. These estimates exclude verifying an operating system.

## Full acceptance

The amd64 Linux suite ran from 01:44:25 to 02:21:42 EST in 37m17.194s
against a 30–50 minute estimate. The same code passed on ARM64 Linux
from 01:45:29 to 01:46:48 (79.002s) and Apple Silicon macOS from
01:45:30 to 01:46:57 (86.971s). Each ARM host also ran forced rebuilds.

| Library | Modules | Declarations | Dependency modules | Kernel items | Rejected mutations |
| --- | ---: | ---: | ---: | ---: | ---: |
| Execution | 25 | 323 | 111 | 1,735 | 30 |
| Leaf | 6 | 72 | 127 | 1,650 | 13 |

Both ARM hosts matched the 76-byte scalar routine and both 20-byte
NEON instances, detected five linked executable mutations, checked
257 direct budgets and 641 paired limits, and passed both exhaustive
byte-pair SIMD tests and the 49 overlap cases.
