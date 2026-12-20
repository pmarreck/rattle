# Packed byte XOR

The first operation is bitwise exclusive OR of corresponding unsigned
bytes. It has a simple scalar specification, needs no rounding policy
and exercises more than one vector width. The
[plan](PLAN.md) tracks both architectures. No speedup has been measured.

## What AnTT checks

[Packed.antt](../../../lab/determinism/domain/src/Packed.antt) works with
Rattle's upstream `plan_for` and `run_actions`. If both evaluations have
the specified destination shape and read matching byte operands in each
lane, `plans_agree` identifies the entire plan, including assembly of
the result. Neither unrelated locals nor a different NaN choice index
changes that result. Induction on the lane count proves that running the
actions returns a list of scalar XOR results without issuing any operation.

[Vector.antt](../../../lab/determinism/domain/src/Vector.antt) puts the
vector operation into a complete MIR function. For any target context
and lane count, `contract` proves that the function returns the packed
`zip_with bit_xor` of its two input lists. It assumes typed arguments and
result, a matching shape, successful lane reads and input byte bounds.
The `example` theorem checks one 16-byte call on the amd64 target with
no premises. Swapping two expected lanes must break its proof.

The MIR function is hand-written. The executable tests below exercise
separate implementations. The [scalar filter](../mir/results.md) still
rejects vector statements. Extending the filter requires a proof about
the accepted program, including its loads, stores and calls.

## Test vectors

For each pair of bytes `a, b`, lane `i` gets `a + 17i` and `b + 29i`
modulo 256. At each fixed position these translations permute the
inputs. The 65,536 vectors therefore cover every byte pair in every
tested lane. They do not cover every combination across lanes.
The independent oracle computes `(x | y) & ~(x & y)` for each byte.

## Timing

Measurements use EST on December 20, 2026. Some tasks ran in parallel.
The first plan and ARM checks were already underway when the SIMD
breakdown was recorded at 08:01. Treat those allocations as retrospective.

| Step | Allocation | Start | Finish | Elapsed |
| --- | ---: | --- | --- | ---: |
| Scalar to vector plan, including the first scalar lemmas | 1 h | 07:49:15 | 07:54:21 | 5m06s |
| Execute the lanes and the complete MIR function | Within that allocation | 08:02:02 | 08:03:42 | 1m40s |
| Prove the natural byte contract and run all three controls | Shared with the [domain work](../domain/results.md) | 08:06:16 | 08:07:24 | 1m08s |
| ARM NEON controls and disassembly | 30 min in the ARM plan | 07:52:00 | 07:54:40 | 2m40s |
| amd64 Rattle contract through the OR refusal | 2 h | 07:53:05 | 08:21:58 | 28m53s |
| 32-byte kernel through a single wide instruction | 1 h | 08:04:54 | 08:24:12 | 19m18s |

For the next similar integer operation, allow 10–30 minutes to adapt the
MIR proof and 15–40 minutes for both Rattle widths with cached library
actions. Allow 10–30 minutes separately for the two ARM checks and 25–45
minutes for full amd64 acceptance. These estimates assume the same build
tools, existing scalar lemmas and comparable disk load. They do not
extend to memory access proofs or a new compiler backend.

## What ran

On amd64, `./dev simd` runs a proved [Rattle binary](../../../lab/simd/amd64/src/main.rt)
with two total functions. Each contract specifies XOR of corresponding
bytes. The driver compares a 32-byte output with the scalar oracle and
with two independent 16-byte calls. The first development build took
22m25s and exposed missing proof obligations for casts in the test
driver. Moving them into bounded loops let the next run pass, reusing
52 of 59 actions. Replacing XOR with OR failed the return contract.
Restoring XOR took 28s and reused 55 actions.

At first the optimizer emitted two 128-bit XORs for the 32-byte return
value, even at O3. Asking the function to store the 32 bytes together
in a mutable output buffer gave a single 256-bit instruction. Its
contract specifies the buffer contents after the call. The
[instruction check](../../../lab/simd/amd64/instructions) also
counts all non-clearing XORs and [checks every linked byte](../metal/results.md).
The original report stopped at the first narrow XOR. A one-byte mutation
showed why that was insufficient. Both narrow instructions appear below.

| Host | Kernel | Observed instruction |
| --- | --- | --- |
| amd64 Linux | Rattle, 16 bytes | `vxorps xmm0,xmm2,xmm0` and `vxorps xmm1,xmm3,xmm1` |
| amd64 Linux | Rattle, 32 bytes | `vxorps ymm0,ymm1,ymm0` |
| ARM64 Linux | C with NEON, 16 bytes | `eor v30.16b, v31.16b, v30.16b` |
| ARM64 macOS | C with NEON, 16 bytes | `eor.16b v0, v1, v0` |

The [ARM checks](../arm/results.md#native-simd-trial) use the same input
pattern on both systems. They test the scalar fallback and detect a
single changed byte at lane 7. The C programs have no Rattle verdict.
Running the same AnTT checker on ARM checks the mathematics, independently
of where the modeled program runs. It provides no proof of the ARM
compiler or of these machine instructions.

## Integrated acceptance

The full amd64 Linux `./test` ran from 08:24:22 to 09:00:34 EST on
December 20, 2026. It took **36m12s** (32m45s user, 6m48s system),
within the revised 25–45 minute allowance. It reused the existing
compiler and built both programs in a fresh 68-action workspace.
Both verdicts ran with no requested axioms. The binaries returned zero,
the two instruction checks passed, and the verifier refused OR, a
changed glyph input and a damaged glyph table. Disk contention affected
source collection and cache checks. The elapsed times measure development
turnaround and say nothing about SIMD throughput.

From the first domain step at 07:49:15 through full acceptance at
09:00:34, the overlapping domain and SIMD work took **1h11m19s**.
The [ARM results](../arm/results.md#integrated-mir-checks) include
the independent native reruns. The next comparable operation can use
the same allocation above until a second measurement is available.
