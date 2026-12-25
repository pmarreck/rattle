# Proving that a whole program finishes, within limits

Status: the design from December 24, 2026, from before the mark for finite streams existed. It describes the published version, where nothing here is proved. A narrower form of part 1 has since been proved in separate work that isn't published yet: a fair run of one Linux x86-64 build can't continue forever if reads on 0 and writes on 1 and 2 get replies, and only finitely many reads return data, writes return zero, or calls are interrupted. Running out of a resource, including stack, can still abort it, and the contract for its result covers a normal exit. The claim in part 1 is the stronger goal. The owner wants all four before `printable-binary` is published.

## What holds without the mark

- `#[total]` functions finish, apart from running out of a resource. Under the usual assumptions total code makes none of Rattle's ordinary system calls, because any of them may block forever: `may_hang = λ _. true` in `rattle/logic/sep/src/Outside.antt`.
- So the driver loop of `printable-binary` is partial. Its contract limits completed calls to 4n+1 when encoding and 2n+1 when decoding. It doesn't say that the next call ever comes.
- **The control:** a driver changed to `loop {}` after encoding still gets a verdict under the usual assumptions (found by astra-rattle). Every version of this work has to refuse it.

## 1. It finishes

**Claim:** if the input is finite, and every read of 0 and write to 1 and 2 returns, the process exits, with the status and the output that its contract gives.

- **Upstream has a proof of this shape.** `logic/contracts/tests/src/Threads/Servers/ToTheEnd.antt` proves that a loop reads descriptor 0 to its end and finishes, under `with_files [] [0]`: no descriptor blocks forever, and 0 gives finitely many bytes. The program there is written in the logic, not in Rattle.
- **What is missing is a way there from Rattle code.** The chosen way is a token, `StandardStreams`: a value of size zero in `std`, like `StdoutSession`. Owning it means that descriptors 0, 1 and 2 answer, and that 0 gives finitely many more bytes. Its model holds a number, how many setbacks can still come (`setbacks_at_most n`).
  - `read` and `write` through the token are `#[total]`. A read that brings bytes makes the number smaller, and so do an interruption and a write that takes nothing. The driver's loop can use that number as its measure with no new syntax.
  - `prompt_rule` in `logic/sep/src/Operations/SystemCalls.antt` replaces `may_rest` in their proofs.
- **How the token reaches a function** (found on December 24, 2026):
  - `setbacks_at_most n` may be copied (`at_most_twice` in `logic/sep/src/State/Setbacks.antt`). It says how many setbacks are left at most, so it is knowledge and not a right that only one owner has.
  - `logic/contracts/src/Main.antt:276` gives `exists setbacks_at_most` to the set-up of a program's ambient state, beside its statics. `pre` in `Forms/RunsMain.antt:91` gives it to `main` too. Both drop it today.
  - `logic/ownership/src/Atom.antt` has the two atoms that the token's definition needs: `is_assumed` and `has_setbacks`. `is_prompt_file` and `is_finite_input` in `logic/contracts/tests/src/Support/Io.antt` are written with the first.
  - The program's arguments come from such ambient state: `finputs` and `input_uses` in `logic/descriptions/src/Io/Inputs.antt`. The token can have an entry beside them, with the bound and with the fact that the descriptors answer. A program that uses the token without the mark on `main` then has no such entry, and doesn't link.
- **Steps:**
  1. `MainMarks` in `logic/descriptions/src/Program.antt` gets a mark for these assumptions, and `claim_of` puts them where `usual_assumptions` is now.
  2. `outside_of` in `logic/statements/src/Linking/Executable.antt` follows the mark, and `Linking/Main.antt` hands `main` the token's resource, which it drops today.
  3. `std` gets the token and its two proofs.
  4. `compiler/proving/statements/src/entry.rt` accepts the mark on `main`, and the verdict prints the assumptions.
  5. The driver of `printable-binary` uses the token, with a measure of (what can still come, what is left to write).
- **Controls:** the endless driver, a driver that reads on after the end, a token made twice, and a `main` that uses the token without the mark.
- **Rejected:** a 64-bit counter of turns as the measure. It would end a healthy run on endless input with a failure, and that breaks the contract (astra-rattle).

## 2. Work

A limit on machine steps, linear in the input. The cost clauses are checked and not proved until [the counting is proved](../cost/proving_the_count.md). astra-rattle's prototype bounds transitions of the linked MIR between two calls. Its extraction of the graph is trusted.

## 3. Memory

**Corrected:** `main`'s contract says nothing about other system calls. `calls_of` counts replies to calls, and by itself it doesn't rule out one that asks for memory. The backend's `Budget.antt` counts mapped bytes and new threads apart, so the claim has to be that both stay zero on every run. The start is separate: the image, the stack, and 256 MiB of address space reserved for tables, which `--table-space` can lower.

## 4. Stack

The program has no recursion. The deepest chain of frames has to be compared with what the start guarantees. Rattle's theorem allows a run to end in a stack overflow today, also for a total program (`linux/specs/Claim.antt`), so the claim has to ask for a normal exit. The start only checks that there is room for a call. astra-rattle ran the program with a stack limit of 28 KiB: it started and then overflowed before its first read, 12 times out of 12. With 64 KiB it worked. By its frames it needs 16,448 bytes when it encodes.

## 5. A minimum rate (the owner's idea, December 24, 2026)

**A rate alone doesn't show that a program finishes** (astra-rattle). A program that keeps writing a byte after the end of its input keeps the rate and never exits, and one that throws its input away can keep it too. The rate has to stand beside the contract that `main` has already, which fixes the output and limits the calls.

**Claim, together with that contract:** for any stretch of a run, the steps outside the kernel are at most A + B · (bytes that calls moved in that stretch). Only positive replies count, by descriptor. A stretch with no transfer costs at most A, including the last one before the exit.

- The contract limits the bytes of a whole run: 4n when it encodes (n read, up to 3n written), 2n when it decodes, 58 for the usage line. A finite budget and the rate give both finishing and a limit on work.
- **Output for input,** for a run that succeeds: from n to 3n bytes when it encodes, and from n/3, rounded up, to n when it decodes. The lower limits should get theorems of their own.
- **A maximum rate for each instruction** needs a lower limit on steps. Our cost clauses only give upper ones.
- None of this limits seconds.
- Rattle's step from machine code to source allows any finite delay between two source steps (`Behavior.antt`, `never_stops`). A rate needs a number there.

## Scope (the owner's decision, December 24, 2026)

First the three standard streams: descriptors 0 (input), 1 (output) and 2 (errors), each with its own limits. Files that a program opens itself and network ports come later.

For `printable-binary`, for n bytes of input:

| Stream | Encode | Decode | Wrong arguments |
|---|---|---|---|
| 0 | read to its end | read to its end | not read |
| 1 | from n to 3n bytes if it succeeds | from n/3 to n bytes if it succeeds | nothing |
| 2 | nothing | nothing | one attempt to write the usage line |

The contract covers completed calls today. A call that is still in progress has to be covered too.
