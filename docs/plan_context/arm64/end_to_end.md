# ARM64, end to end

Owner's decision, 2026-12-24: the two programs have to be proved on ARM64 too, on Linux and on macOS, before we post the project anywhere. This is a design. Nothing here is built yet.

## Two ways

- **A proved backend,** like upstream's for x86-64. It would cover the programs that the backend can translate, under its stated assumptions. Upstream's code generators for x86-64 have about 1.2 million lines of AnTT, and its whole backend about 1.8 million, without tests.
- **A checked translation of each finished executable.** An untrusted tool compiles the program and writes a certificate. AnTT checks the certificate against the exact bytes. The soundness of that check is proved once.

We take the second way. The reviewer, astra-rattle, recommends it as well. It covers only the executables that we check, so a text that says more would be wrong.

## What the theorem has to say

For one executable, ELF or Mach-O, and the exact MIR that was proved, with all that it links:

1. The checker finds the control flow and the reachable instructions from the bytes themselves.
2. From every valid start, each run of the machine code matches a run of the MIR that its proof covers. Extra machine steps need a measure that falls.
3. Every successor is checked. No instruction faults, and none touches memory that it doesn't own.
4. The limits on instructions, memory traffic and stack hold at every point, also in runs that end early or with an error.
5. It covers every run that is allowed, and not one run on one input, as `lab/validator` does today.

It also has to cover the start code, the calls between functions, input and output, how the loader maps the file, and on macOS the stubs and the test for processor features. What the system promises (it answers calls, it keeps to its ABI) is stated as an assumption.

## Order

1. The PrintableBinary function `encode_slice` alone, in a Linux ELF file. The theorem starts at the function's entry, with what the ABI and its `requires` promise, and not at process startup. Its contract says which bytes it writes, how many, and that the rest of the buffer stays. The invariant relates bytes read, bytes written, room and work left.
2. Four controls, each refused for its own reason: a changed branch, a changed store offset, a limit below the cost of a run that we show, and one changed byte in the linked file. That byte has to break either the tie to the reviewed file or a property that is checked, since unused padding may change without harm.
3. The same function on macOS.
4. The whole program `printable-binary`, on both.
5. zlib with gzip.
6. Phones: Android uses Linux's ABI with other start code and libraries. iOS uses macOS's file format with other rules for signing and system calls. Neither is planned in detail.

`Arm64Codegen.Simulate` and `Sound` in `lab/backend/arm64/proofs` may be reused if they are tied to decoded instructions. Today they aren't.

A reader has to be able to see one concrete input beside the theorem and its conditions.
