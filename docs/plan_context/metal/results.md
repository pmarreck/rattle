# What the linked XOR routines actually do

A check for the presence of a SIMD instruction gave us a false positive.
In the verified amd64 test build from `454f88a55`, the 16-byte function at
0x3ca0 uses **two** XORs. Each works on 128 bits, but only its low eight
bytes reach the caller. At file offset 0x3cba we changed byte 0x57 to
0x56 in a private copy. That changed the second XOR into OR. The old
inspection exited 0 after finding the first XOR. The program's independent
test exited 2. This exposed a bug in the inspection. The original binary
passed its test.

## Following the bytes

Run `./dev metal PATH` with the linked packed ELF from the
[experiment](../../experiments.md#inspecting-a-linked-binary).
The [reader](../../../lab/metal/amd64/check) accepts this build's ELF64
layout with one read-only executable LOAD segment. It locates both global
function symbols and checks their ranges against the segment. Each start
offset is the segment's file offset plus the symbol's address minus the
segment's virtual base. The addresses above describe one build only.

| Function | Bytes | Instructions | Data flow |
| --- | ---: | ---: | --- |
| `packed::packed_xor` | 39 | 9 | Four VMOVQ inputs in RDI, RSI, RDX and RCX, two VXORPS, two VMOVQ results in RAX and RDX, RET |
| `packed::wide_xor` | 42 | 10 | Two halves of each input loaded from RDI and RSI at offsets 0 and 16, two VINSERTI128 joins, one YMM VXORPS, one 32-byte store through RDX, VZEROUPPER, RET |

1. [Decode](../../../lab/metal/amd64/src/Decode.antt) checks each
   instruction, including operands, with the upstream x86 decoder.
   The reader generates AnTT equalities between the concatenated
   encodings and **every byte** of each linked function. Any change in
   encoding needs fresh evidence, even if the result would be equivalent.
2. [Run](../../../lab/metal/amd64/src/Run.antt) evaluates the decoded
   instructions in a restricted model. For arbitrary inputs, the result
   registers or the stored block contain the corresponding word XORs.
   Missing instructions and unmodeled operations fail the match.
3. [Lanes](../../../lab/metal/amd64/src/Lanes.antt) relates the upstream
   packed logical operation to XOR of each byte. [Contract](../../../lab/metal/amd64/src/Contract.antt)
   then proves that converting the result gives the value returned by
   the [MIR kernel](../../../lab/determinism/domain/src/Vector.antt) when
   its arguments, shape, reads and output meet the [typed premises](../../../lab/determinism/domain/src/Refine.antt).
4. Change the second narrow XOR and the second wide load's displacement
   from 16 to 0. Both generated equalities must fail by name. Independently
   change the modeled return register from RDX to RCX. The register result
   theorem must fail. The checker never runs a submitted executable.

The [ARM proof](../arm64/results.md) uses the same scalar law. It checks
20 linked bytes on both operating systems, including the return. That
function is hand-written assembly. The earlier C intrinsics are separate.

## Where the proof stops

We trust the ELF reader, symbol selection and transfer into AnTT. The
amd64 proofs assume the specified register layout, AVX and AVX2 support,
valid input snapshots and output range, a valid return and no interfering
writes. The projected model stops at RET. It has no stack, instruction
fetch, page faults, asynchronous events or complete architectural state.
Proving that upstream x86 execution refines this projection remains open.
These checks also leave the exact connection from compiler MIR to the
hand-written kernel open. The normal Rattle verdict and independent
runtime comparison remain mandatory.

## Measurements

These intervals overlap. All times are EST on December 20, 2026. The
initial budget was recorded at 09:12:19.

| Step | Estimate | Start | Finish | Elapsed |
| --- | ---: | --- | --- | ---: |
| Inspect the ELF and fool the old check | 10–20 min | 09:12:19 | 09:13:01 | 42 s |
| Decode both routines, including the wide insert | 45–120 min | 09:13:01 | 09:23:44 | 10m43s |
| Prove the register and memory results and connect the lanes to MIR | 45–120 min | 09:23:44 | 09:28:50 | 5m06s |
| Extract, mutate and check both images uncached | Part of 30–60 min | 09:28:50 | 09:31:34 | 2m44s |
| Provision and run the integrated launcher with the extra register control | Remainder | 09:31:58 | 09:44:06 | 12m08s |

The integrated check accepted 49 declarations over 454 dependency modules.
Its positive AnTT pass took 8.82 seconds. Most of the launcher wait was
outside AnTT. Allow 10–25 minutes for another already-modeled integer
operation with similar arguments, 10–30 for new operand forms and tests,
and measure Nix and fresh builds separately. This estimate excludes the
proof relating the projection to the full machine.

The original one-byte false positive failed at `narrow_match` when
resubmitted through `./dev metal` at 09:56:16–09:56:23. The first
integrated amd64 `./test` ran from 09:37:43 to 10:16:05, overlapping
the launcher and separate machine work. It took 38m21s by the shell
timer, within the 25–45 minute estimate. The new linked functions matched
all 81 bytes. The three mutations above and the independent OR, glyph
input and glyph table controls all failed as expected. Allow 30–60
minutes for the next fresh suite given variable checkout and disk costs.
