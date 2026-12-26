# How much stack do four functions need?

[The example](chain/src/main.rt) calls two functions in sequence. The first
one returns before the second starts, so their frames never have to fit at
the same time. The second call passes four arguments. The baseline x86-64
compiler reserves another 16 bytes just for that call, even though all four
integers go in registers.

**AnTT proves a 400-byte bound for the model of this example.** A small
[Lua program](layout.lua) reads the [recorded instructions](frames.txt)
and reconstructs the calls, their depths and the local peaks. The test
compares those declarations with the [model](src/Chain.antt). We trust
the disassembler and this translation. No theorem here rules out stack
overflow in the executable.

## Count from just before the call to main

Each call pushes an 8-byte return address. The function saves the old frame
pointer in another 8 bytes before checking room for its fixed storage.
The entries in the last column count from the same starting point.

| Function | Depth before call | Two saved words | Fixed storage | Depth after opening |
| --- | ---: | ---: | ---: | ---: |
| main | 0 | 16 | 96 | 112 |
| middle | 112 | 16 | 112 | 240 |
| few | 240 | 16 | 96 | 352 |
| many | 256 | 16 | 128 | 400 |

After `few` returns, the depth is 240 again. The extra 16 bytes before
`many` take it to 256. At 400 bytes of room, all five modeled comparisons
pass. At 384, the argument check still passes, but the check for the fixed
storage of `many` fails. These are predictions from the model. The test
doesn't shrink the process stack to either size. Startup and the separate
runtime reserve below the stack limit are outside this count.

[Weight.antt](src/Weight.antt) proves the bound for every finite prefix of
a run given local peaks, possible calls and a valid bound for each reachable
function. [Call.antt](src/Call.antt) proves the arithmetic of a direct
call, including the signed comparisons and subtraction without wraparound.
Its premises include the position of the stack pointer, an address below
2^47 and sufficient initial room. We have yet to prove that the binary
provides the right addresses, visits only the listed edges and stays
within the declared local peaks.

## Reproduce the checks

On x86-64 Linux run `./test` from the repository root. Its two relevant
steps are as follows.

1. [The model check](check) compares three arithmetic definitions with the
   compiler source and checks the reconstructed graph. It tests a wrong
   call depth and four unsupported changes to the instructions. Then it
   checks the proofs and requires eleven deliberate changes to fail at the
   intended proof. To run just this step with the project's `antt` and
   `luajit` on PATH, use `bash lab/stack/check`.
2. [The verdict run](../verdict) asks the compiler to prove the Rattle
   contracts and link the example, executes it, then [compares](check-frames)
   the disassembly with the recorded instructions through each return.
   The comparison ignores instruction addresses and uses symbols for
   branch targets. Inspect any difference before changing the record.

## Why a tool can report 960 bytes

The compiler's [stack-depth estimator](../../rattle/tools/stack-depth/README.md)
allows [112 bytes per call and 48 per parameter](../../rattle/tools/stack-depth/src/frames.rt)
to cover cases including calls through an extra helper. For the fixed
sizes above, it charges 208 for `main`, 320 for `middle` and 432 for `many`.
That adds up to 960. It is a conservative estimate for this example. The
estimator itself has no correctness proof.
