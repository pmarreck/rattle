# One serialized program on two architectures

For [shared.rt](../../../lab/determinism/mir/shared.rt), the proof starts
with bytes from the compiler's input. It ends with an observation from
each of two instruction models. For a successful run they both return
42, with two sequential calls to the same leaf function. For a short
budget they both report stack overflow. Each target has its own cutoff.

| Routine | Minimum reservation | What happens below it |
| --- | ---: | --- |
| Baseline amd64 Linux | 320 bytes | A frame guard jumps to the trap handler |
| Handwritten AArch64 Linux and macOS | 32 bytes | The initial guard returns 256 before writing a frame |

The caller supplies the ARM allowance. On amd64 the budget is the
distance from the stack pointer before CALL to the threshold in R15.
The [startup calculation](launch.md) shows how this distance can vary
between launches with the same Linux stack limit.
The different frame layouts explain the different numbers. They say
nothing about the relative efficiency of the two processors.

## What AnTT checked

1. [Reader](../../../lab/determinism/runs/src/Reader.antt) and
   [Serialized](../../../lab/determinism/runs/src/Serialized.antt) read the
   13-byte header and the entire 258-byte application crate. The nested
   lengths must agree and every subrecord must be consumed. The proof
   recovers the entry ID, type depth 128, arguments, slots, both calls
   and the XOR. Linking the decoded application gives the exact
   [machine program](../runs/results.md) used in the earlier proof.
2. An earlier crate may contain arbitrary unrelated code. If it defines
   none of the three reachable IDs, lookup in the upstream linker gives
   the same three functions with any syscall table. For any successful
   static initialization, [Statics](../../../lab/determinism/runs/src/Statics.antt)
   proves that the resulting memory has no pending thread-local cleanup.
   [Relink](../../../lab/determinism/runs/src/Relink.antt) retains that
   memory and constructs a metered path. Every metered halt agrees with
   the amd64 observation and has an empty application event list.
   No metered prefix deadlocks and a fair run cannot continue forever.
3. [Decode](../../../lab/determinism/runs/src/Decode.antt) fetches at the
   current offset in the linked amd64 functions. [X64](../../../lab/determinism/runs/src/X64.antt)
   tracks the relevant registers, aligned stack cells, return links,
   guard decisions and calls. A successful path uses 67 instructions
   including the last return. With fuel 66 that return is missing.
   [Agreement](../../../lab/determinism/runs/src/Agreement.antt) compares
   the modeled observation to a reachable outcome and all metered runs.
4. [Bridge.both](../../../lab/arm64/src/Bridge.antt) connects that decode
   and amd64 observation to execution of the 76 linked AArch64 bytes.
   For every natural metered budget, subtract 288 and clamp to the
   unsigned 64-bit range to get a paired ARM allowance. The [ARM proof](../arm64/bridge.md)
   also handles every other pair on the same side of the two cutoffs.
   The refusal paths differ. Only successful runs share the full call history.

## Inspecting the binaries

The [test-only extractor](../../../lab/determinism/mir/extract.lua) walks
10,149 core function records and 5,044 declarations to reach the
application at zero-based offset 3,246,688. It compares both slices
with the AnTT literals and rejects shadowing, a changed count, truncation,
trailing input and an altered literal. The [compiler driver](../../../lab/determinism/mir/compile)
also checks the [full stream fingerprint](../runs/results.md#what-changed-after-inspecting-the-compiler-input)
before compiling that file.

The [native probes](../../../lab/determinism/mir/stack) compare the 204
function bytes and three trap bytes against the ELF section and load
segment. Eighteen probes exercise the original handler or a preflight
guard. Six more replace only the handler to inspect the deepest write
and check every aligned sentinel beyond it through depth 328.

| amd64 budget | Last function entered | Deepest write in bytes |
| ---: | --- | ---: |
| 0–95 | main | 16 |
| 96–207 | twice | 112 |
| 208–319 | first flip | 224 |
| 320 or more | second flip | 256 |

The deepest write on success is smaller than the reservation. On failure
the return link and saved frame pointer can already be below the logical
threshold. A caller needs real accessible stack even to get a clean trap.

## Trust boundary

The extractor and the check that file bytes correspond to the loaded
instructions are outside AnTT. The proof reads a fixed subset of the
serialization format. It assumes successful placement for the full link.
It supplies no proof that Linux provides a particular initial memory.
The instruction models cover the encodings in this example. They require
ordinary mapped memory, nonwrapping addresses in the positive signed
range, a valid calling convention and uninterrupted execution.
The ARM comparison uses the same MIR semantics as the amd64 example.

The experimental compiler uses unproved baseline generation. General
compiler correctness, the [backend premises](../runs/results.md#where-the-backend-theorem-stops),
the OS and other admitted programs remain outside this claim. This
scalar example exercises no SIMD or Apple-specific instruction.

## Agent time

December 21, 2026 EST, starting from dfb2d6c0b with a warm compiler.
Intervals overlap with [ARM work](../arm64/bridge.md#focused-checks-on-2026-12-21-utc)
and testing. The original 1–2 hour allowances for each serialization
step included uncertainty about format and linkage.

| Work | Estimate | Measured interval | Elapsed |
| --- | ---: | --- | ---: |
| Locate frames and build extractor | 10–25 min | 00:53:07–00:55:12 | 2m05s |
| Read the crate and prove lookup | 25–55 min | 00:55:12–00:56:54 | 1m42s |
| Generalize metered execution and test extraction | 15–35 min | 00:56:54–01:04:10 | 7m16s |
| Decode amd64 | 20–60 min | 01:04:25–01:04:52 | 27s |
| Execute the guards, calls and returns | 25–80 min | 01:04:52–01:06:00 | 1m08s |
| Compose results and run local controls | 15–40 min | 01:06:00–01:08:05 | 2m05s |
| Prove cleanup safety | 10–25 min | 01:08:36–01:09:41 | 1m05s |
| Prove progress after linking | 5–15 min | 01:09:41–01:10:36 | 55s |
| Uncached execution proofs and 24 refusals | Included | 01:10:54–01:11:54 | 59.445s |

For another small scalar fixture using the same encodings, allow 3–8
minutes for extraction, 5–15 for the machine proof and 3–8 for controls
before full acceptance. A new instruction family or memory model needs
a separate estimate.

The full amd64 Linux suite ran from 01:12:03 to 01:43:38 in 31m34.982s
against an estimate of 30–50 minutes. It checked 297 Execution declarations,
111 dependency modules, 1,703 kernel items and all 24 refusals. The
[combined ARM suites](../arm64/bridge.md#combined-snapshot) ran in parallel.
