# AArch64 XOR leaf

Initial estimate on 2026-12-20, UTC. Start about 14:12. Allow 20–50 minutes
for this trial with the checker ready. Budget 5–10 for the instruction and
ABI slice, 5–15 for the proof and its MIR connection, 5–15 for independent
checks and 5–10 for documentation and review. Exclude compiler bootstrap.

## What the checker proves

The [leaf](../../../lab/arm64/xor.s) takes two readable byte pointers in
X0 and X1 and a writable byte pointer in X2. Both assembly
targets produce the same little-endian A64 text. Each row is one word.

| Offset | Word | Effect |
| ---: | --- | --- |
| 0 | `3dc00000` | Load 16 bytes from X0 into Q0 |
| 4 | `3dc00021` | Load 16 bytes from X1 into Q1 |
| 8 | `6e211c00` | Compute V0.16B XOR V1.16B into V0 |
| 12 | `3d800040` | Store Q0 at X2 |
| 16 | `d65f03c0` | Return to X30 |

* [Word](../../../lab/arm64/src/Word.antt) packs low-address bytes into
  low-order bits. Both inputs and their whole-register XOR fit in 128 bits.
  Extracting any byte of XOR distributes over XOR. The round-trip lemma
  recovers each original byte from its packed input.
* [Machine](../../../lab/arm64/src/Machine.antt) decodes the literal bytes
  using A64 register fields and fixed opcode bits. Its `executes` theorem
  computes the complete final record for any initial state. General
  registers are unchanged, Q0 holds the result, Q1 holds the second input
  and all remaining Q registers are preserved. The only changed memory is
  within 16 bytes starting at X2. Both inputs come from the original
  memory, so partial overlap is allowed. `written` proves the scalar XOR
  formula for each destination byte given byte-sized inputs.
* [Contract](../../../lab/arm64/src/Contract.antt) proves `agrees` by
  combining execution with the existing
  [MIR vector contract](../../../lab/determinism/domain/src/Vector.antt).
  Its hypotheses require a Rattle context with two well-typed values,
  correct lane reads matching the two input regions, byte bounds and a
  well-typed packed result. The witness is the returned machine state.
  Packing the 16 bytes at its destination yields the value of the pure
  MIR computation.

The [Nix check](../../../nix/arm64.nix) runs the
[driver](../../../lab/arm64/check) in a private writable source tree.
It assembles both ELF and Mach-O objects with LLVM, compares their complete
text sections with each other and with the literal in the theorem, then
checks AnTT with a fresh cache. On each ARM OS it links the corresponding
object twice. For each executable it resolves the native symbol, converts
the virtual address through its text section to a bounded file offset and
compares those 20 bytes again before calling it. A separate copy must
disagree at just byte 10 (zero-based), changing `21` to `20` in hex. This
changes the second EOR source from V1 to V0. That copy is never executed.

## Assumptions at the machine boundary

The model covers only zero-offset LDR/STR Q with a general register base,
128-bit EOR and RET X30 from the [Arm A64 instruction set](https://developer.arm.com/documentation/ddi0602/latest).
It consumes an immutable instruction stream starting at the entry PC.
The data addresses and register values use natural numbers. Relating them
to a real call assumes a valid aligned entry, a valid return in X30,
ordinary little-endian memory accessible across each 16-byte range without
wrap or traps, permitted unaligned data access and enabled Advanced SIMD.
The store cannot modify code. There are no concurrent writers, devices,
pointer tags, page faults, memory-ordering effects, asynchronous exceptions
or speculation in the model.

The calling convention follows [AAPCS64](https://github.com/ARM-software/abi-aa/blob/main/aapcs64/aapcs64.rst)
and [Apple's arm64 rules](https://developer.apple.com/documentation/xcode/writing-arm64-code-for-apple-platforms).
V0 and V1 are caller-saved. The leaf uses no stack, X18 or frame-pointer
updates. It models an ordinary unsigned return. A caller using a different
entry or return convention needs a separate argument.

This is a hand-written assembly leaf and a hand-written semantics for a
small instruction subset. Trust includes those semantics, AnTT with its
configured native extensions, the file and symbol readers, the loader and
the hardware. The claim stops at the function. It does not establish that
a compiler emitted it from Rattle source, verify the C harness, prove the
dispatch path, or validate the decoder against Arm's entire formal ISA.

## Apple Silicon and optional instructions

Feature probes on 2026-12-20 at 14:28:02 UTC found
`hw.optional.arm.FEAT_SHA3`, `FEAT_SME` and `FEAT_SME2` set on the M4 Max.
The Linux guest's CPU feature list exposed `asimd` and `sha3`, but neither
`sme` nor `sme2`. Those are observations on one host. Runtime dispatch
must use [Apple's feature queries](https://developer.apple.com/documentation/kernel/1387446-sysctlbyname/determining_instruction_set_characteristics)
or [Linux ELF capabilities](https://docs.kernel.org/arch/arm64/elf_hwcaps.html)
on the executing system, with a scalar fallback when unavailable.

An incremental SIMD target is [Arm EOR3](https://arm-software.github.io/acle/neon_intrinsics/advsimd.html)
for three inputs after checking FEAT_SHA3. Two ordinary EORs provide an
Advanced SIMD fallback. [Arm SME](https://developer.arm.com/community/arm-community-blogs/b/architectures-and-processors-blog/posts/arm-scalable-matrix-extension-introduction)
and SME2 would require modeling streaming mode, vector length and ZA
state, plus [OS support](https://docs.kernel.org/arch/arm64/sme.html).
These are optional Arm extensions.

The first Apple-specific ABI target is a separately compiled
[arm64e return path](https://developer.apple.com/documentation/security/preparing-your-app-to-work-with-pointer-authentication)
with compiler-managed signing and authentication. Its calling convention
is Apple-specific. The underlying instructions are Arm extensions.
For matrix work, [Accelerate BLAS](https://developer.apple.com/documentation/accelerate/blas)
offers a documented API, with implementation choice left to Apple. No
public Apple ISA contract for direct use of proprietary matrix opcodes
was identified. No Apple-private opcode, arm64e return or optional SIMD
extension was executed or verified here.

## Trial log

All times are UTC on 2026-12-20, starting from `454f88a55` with the pinned
Nix toolchain. The checker used two jobs. The standalone check imports
`nix/arm64.nix` with `pkgs`, the native `antt` and `domainFiles` from
`units.files.domain`. Native timings include assembling both targets,
checking AnTT and exercising both linked harnesses and refusal controls.

| Time | Observation |
| --- | --- |
| 14:12–14:17:30 | Scoped the ISA and ABI and checked the initial lane model. The first successful local check took 3.46 s for 22 declarations. |
| 14:18:14–14:21:38 | Restored the private guest, built and ran the initial model on Apple Silicon macOS in 5.241 s and Linux AArch64 in 18.535 s, including downloading LLVM. |
| 14:21:38–14:27:03 | Replaced the lane model with a packed-register proof and added Q register preservation. Local AnTT accepted all 31 declarations in 8.95 s. |
| 14:27:03–14:29:23 | Extended the comparison from objects to executables. An early section reader closed its pipe before LLVM finished. Revised it to consume all output and propagate errors. |
| 14:29:35–14:29:38 | Linux AArch64, kernel 6.18.33 under hardware virtualization, 2.987 s. ELF entry offsets were 1840 and 1180. |
| 14:29:36–14:29:40 | macOS Apple Silicon, Darwin 27.2.0, 4.325 s. Mach-O entry offsets were 15992 and 16120. |
| 14:30:19–14:32:51 | Linux x86_64 independently assembled both objects, checked the 31 declarations in 6.38 s and rejected all four proof mutations. Native ARM execution is confined to the two ARM runs. |
| 14:30–14:33 | Reviewed Apple feature and ABI guidance and recorded the evidence. About 21 minutes total, within the 20–50 minute estimate. |

Both native runs checked 31 declarations, 96 dependency modules and 1222
kernel items reported with native extensions. Neither had holes or
rejections in the positive check. Both rejected the altered EOR input,
store address and RET at `executes`, and replacing XOR with OR at
`written`. Both linked executables per host detected their changed byte.
The native tests covered every pair of input bytes at every lane across
65,536 generated vectors, detected a divergent lane 7 and exercised 49
destination offsets with unaligned sources and surrounding memory checks.
The vector pairs do not exhaust the 256-bit input space.

## Integrated checks

The final version shares the lane list proof with amd64. On December 20,
2026 UTC, Linux AArch64 passed `./test` at 14:38:19–14:38:34 and again
at 14:38:44–14:38:52. Native macOS passed at 14:38:19–14:38:39 and
14:38:45–14:38:56. Both checked 30 leaf declarations over 97 dependencies
and refused all four proof mutations. Both ran the two linked executables,
detected both one-byte changes, covered 65,536 vectors and passed all 49
destination offsets. The shared domain check accepted 82 declarations
and refused five changes. The pilot accepted 60 and refused two changes.
Budget 10–25 minutes for the next small extension using the same ABI
and checker, with guest startup and new instruction semantics timed separately.
