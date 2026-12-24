# The models against real processors

The checker in [`lab/validator`](../README.md) runs programs in models of ARM64 and x86-64 that we wrote by hand, so a mistake in a model can hide a mistake in a program. Here one step of each model is compared with real processors.

| Processor | Records | Forms measured, of those that the decoder accepts |
|---|---|---|
| Apple M4 Max (ARM64) | [221](arm64_m4_max.txt) | 61 of 62 |
| AMD Threadripper 3990X, Zen 2 (x86-64) | [138](x64_amd_zen2.txt) | 46 of 46 |
| AMD Ryzen 9 7940HS, Zen 4 (x86-64) | [138](x64_amd_zen4.txt) | 46 of 46 |

The two AMD processors ran the same statically linked binary (SHA-256 `c83d3ddf4558e1d50cb49ef482c0569f26362f6bec61053905f00f2a4de79619`). Their records differ only in what `cpuid` and `xgetbv` say about the processor itself, in three of the 138 cases.

For each record, one instruction ran alone from a chosen state. The record has the state before and after it, with a window of 256 bytes of memory:

- **ARM64**: `pc`, `sp`, the flags, x0 to x30, v0 to v31, the streaming mode, and z0, z1 and p0 in that mode.
- **x86-64**: `rip`, the 16 general registers, the status flags, and ymm0 to ymm15.

In one record of each x86-64 set the instruction ends the program. It has the state before and the exit status.

A second run on each processor gave the same records, byte for byte. The programs that measure are in [collect](collect).

[replay_arm64.lua](replay_arm64.lua) and [replay_x64.lua](replay_x64.lua) turn every record into a theorem. It says that the decoder finds the form of instruction that was meant, and that one step of the model from the state before has the recorded effects:

- **ARM64**: all that the record has, except FPCR, FPSR and SVCR. The replay checks that SVCR agrees with the streaming mode.
- **x86-64**: `rip`, the general registers, the zero and carry flags, ymm0, ymm1 and the window. The model's note that the upper halves of the vector registers may be in use must be set whenever they are.
- **`cpuid` and `xgetbv`**: for the registers that they fill, only the bits that ask for AVX2.
- **The end of a program**: only the exit status.

A record is one choice of operands. The theorems don't compare the model's own counts of memory traffic and stack depth. The validator's check generates and proves them each time. A new form without a record stops the build. So does a record that is gone from the [lists](arm64_cases.txt) [of cases](x64_cases.txt).

The form without a record is `svc #0`, which the model knows only as Linux's `exit_group`. macOS has another convention.

**Controls**: the check changes selected fields by one bit each, and puts eight mistakes into the models. It also tries a sample of records that contradict themselves, lack a field, or are missing. All have to be refused.

## What it found

ARM64:

- Saves and loads of d8 to d15 moved no values in the model, and entering or leaving streaming mode left v0 and v1 in place. So a program that gave its caller the wrong d14 and d15 was accepted.
- `whilelo` sets the flags. The model left them alone.
- `smstart` in streaming mode changes nothing, and `smstop` outside it does nothing. A first repair of the model had this wrong.
- An access whose base is a misaligned `sp` raises a bus error, although the same address works through another register. The model allowed it. This was a separate test, and is not among the records.

x86-64, where the model before these repairs disagrees with 29 of the 138 records:

- `add`, `sub`, `and` and `xor` on 64 bits set the flags, and the model left them alone. So a program that compares, adds 0 and then branches was accepted, with the result 171. The processor gives 90.
- In the forms of `add`, `cmp` and `and` that take an 8-bit constant, its sign is extended. The model took 0x80 and more as positive.
- `vmovd` moves four bytes and `vzeroupper` clears the upper halves. The model moved one byte, and cleared nothing.

## A whole ARM64 program, and nine broken copies

[arm64_m4_max_program.txt](arm64_m4_max_program.txt) has runs of the 77-byte program from `WitnessConj77.antt` on the same M4 Max. A test program had a copy of its 1,280 bytes of code. It put its own values into x19 to x29, d8 to d15 and `sp`, called `main`, and looked at them again. The word that says whether there is SME2 was already set, so this doesn't cover the first call, the loader or macOS's own start code.

| Runs | Result | The caller's values |
|---|---|---|
| The program, with SME2 and without | 171, which is right | All kept |
| The same loads in another order | 171 | All kept |
| Nine copies with one or two words changed | 171, each of them | Lost: some of d8 to d15, x19, x28 or `sp` |

A test of the result alone passes all nine. The checker refuses each of them, and accepts the other order.

## What it doesn't cover

- Other processors, such as Intel's, and other values than the ones we chose. A record is one case, and not a proof for all inputs.
- Instructions that fault, apart from the test above, and effects between instructions.
- State that the models don't have. On ARM64 that is FPCR and FPSR. On x86-64 it is the overflow, sign, parity and auxiliary carry flags, and ymm2 to ymm15. For those, the replay checks the records alone: they stayed as they were, or lost just their upper halves to `vzeroupper`.
- On ARM64, a streaming vector length other than 64 bytes. The runs with a shorter length rest on the model alone.
- What `cpuid` and `xgetbv` answer. The model makes it up, and is compared only on the bits that ask for AVX2.
- Where the programs keep the word or byte that remembers what the processor can do. The models hold its value apart from the rest of memory.
