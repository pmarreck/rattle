# Goal: two programs that can't let you down

Owner decision, 2026-12-24. This is the near-term goal, and other work gives way to it.

We build two command-line programs in Rattle, `zlib` (with gzip) and `printable-binary`. Each states strong promises about itself, and the build fails if a promise isn't proved. Anyone can watch that happen in the browser, and see why it matters.

**A gap that we admit to is still a gap.** A promise counts only when it is proved. What a proof takes for granted is listed next to it.

## Done means

| # | Goal | Done when | Today |
|---|---|---|---|
| 1 | Two proven programs | Both are built from Rattle source with every proof on, and none skipped | Upstream proves its zlib library against a reference decoder, with a round trip if there is room for the output. Its two command-line examples can abort when memory runs out, have no proof that they end, and lack gzip. Our `printable-binary` is a library whose two buffer functions are proved to write the right bytes, for inputs of limited size |
| 2 | Strong promises, and no undefined behavior | Every promise below is proved for both programs | None is proved yet for a whole program of ours |
| 3 | They pass proofs and their own tests | One command runs both, and also runs the test suites of the existing C and Zig programs against ours | Separate scripts. Our native self-tests are built without proofs. The existing suites haven't been run against ours |
| 4 | x86-64 and ARM64 | Both programs run and pass their tests on Linux x86-64 and on an Apple Silicon Mac, and the translation is proved for each before we claim anything about the machine code | Upstream's x86-64 backend is proved for programs without foreign code. Our ARM64 emitter has no proof, handles numbers and small byte arrays, and can't compile either program |
| 5 | Limits on CPU and memory | The limits cover a whole run, with its libraries, allocations, stack and failures, at every point of it. The counting is proved, and abstract steps and bytes are tied to the real machine | Limits are checked, and the counting is trusted. Its charges for `core` were too low until they were compared with the bodies |
| 6 | Faster than the existing programs | On a pinned set of files, with the same decoded bytes and a comparable compression ratio, repeated measurements show less CPU time than C zlib and the Zig `printable-binary`. The same source built with and without checks shows how much comes from dropping them, and how many were dropped | Upstream reports preliminary speeds for zlib. Nothing isolates the effect of the checks. `printable-binary` isn't measured |
| 7 | Shown in the browser | A developer without training in mathematics can follow each step, break it, see which promise refuses, repair it, and run the result. Each result says whether it is a live proof, a model or a recorded run, and of which version | The page has a proof checker and toy models, and neither program |

## The promises

What usually takes a program down, and what has to be proved so that it can't:

| Failure | Promise |
|---|---|
| Reading or writing outside a buffer, use after free, double free, uninitialized memory | It can't happen for any input |
| Integer overflow, division by zero, a failed assertion or any other crash of its own | It can't happen for any input |
| Hanging | Its own work always ends. A whole run ends if the input ends and each read and write returns and makes progress. Retries have a limit |
| Wrong output | Decoding what was encoded gives back every byte. Each direction matches the published format, stated on its own, and `printable-binary` writes its one canonical form |
| Refusing good input | Valid input within the stated size succeeds, if memory and I/O allow. A program that always fails doesn't pass, and neither does a condition that nothing can meet |
| Accepting bad input | Input that the format calls malformed is refused with an error. Some damage gives another valid file. A checksum catches most of that, and not all. For gzip we state what happens to checksums, several members and trailing data |
| Stack overflow | The stack it needs is known before it runs, and fits in what it gets |
| Running out of memory | Its peak memory has a stated limit for each input size, and a refused allocation is an error and not a crash |
| Decompression bombs | The limit is checked before any work, growth or output that would pass it |
| A failed or partial read or write | Short transfers, end of file, a write of zero bytes and errors are handled, and part of the output is never taken for all of it |
| Different output on another machine | The same input, options and metadata give the same bytes on x86-64 and ARM64 |

What stays outside: a killed process, broken hardware, a faulty kernel, and mistakes in the proof checker, the compiler's front end or the processor models. The page has to say so.

## Controls that we already have

| Case | On December 24 | What has to happen |
|---|---|---|
| `decode_slice` changed to store a zero for a valid glyph that is the whole input | Accepted that morning, and refused since its contract states the output | Refused for the wrong byte |
| `decode_slice` changed to store a zero as the third byte of four. Tests of all inputs of up to three bytes pass | Refused. The test gives it generous cost limits, so that only the proof about the bytes is left to refuse it | Refused for the wrong byte |
| A round trip of 333,334 spaces, encoded in 1,000,002 bytes | Outside the decoder's stated limit that morning. The limit now covers all that the encoder writes | Succeeds |
| A write that takes zero bytes, again and again | Upstream's zlib command line keeps trying | Ends with an error after a stated number of tries |
| A damaged stream followed by good data. The Zig program prints what it can and fails, or with `--strict` prints nothing and fails | No command line yet | One of the two, stated and proved |

## Decisions

- **zlib starts from upstream's example** and not from our `lab/codec/zlib`. We add gzip, limits, failure of allocations and ARM64.
- **ARM64 comes in two steps**, and the page never blurs them. First the programs run there and pass their tests. Then the translation is proved. The second step is the largest piece of work here.
- **No speed claim without its measurement**: the files, the machine, the versions, and repeated CPU times. Instruction counts alone don't show that a program is faster.

## Show the limit beside ordinary runs

Wherever we publish a proved limit, including the README and Show & Tell, put measured counts for ordinary files beside it. Readers should be able to see what a run typically costs as well as what the proof guarantees for every input the contract covers.

Start with zlib decompression. Use a text document, source code and an image. Add a file chosen to make the decoder work particularly hard. Call it the worst case only if we can prove that. Give each file its own row with its input and output sizes, the limit evaluated at the relevant sizes and the observed cost. State the output capacity and other assumptions used to compute the limit. Include the files or a reproducible recipe and verify the output.

Compare a step limit with counted abstract steps. Report retired instructions separately, alongside repeated CPU and elapsed times for the exact executable on each target. Only compare counts that cover the same work in the same units. For instance, bytes allocated over the run and peak live bytes answer different questions. Label measurements of C zlib and Zig PrintableBinary as measurements and use the same files and operations as for Rattle.

## Order of work

1. Finish the reviews: the binary checker, and every public document.
2. Rebuild the compiler with the stricter rules for loops, the corrected costs and the soundness fixes.
3. One small, complete case of `printable-binary`: the stream functions tied to the specification, on x86-64 and natively on an Apple Silicon Mac, and in the browser. The visitor changes one byte of the mapping, sees which theorem refuses it, repairs it and runs it. Next to it stands the old promise about lengths, which accepts the wrong byte.
4. All of `printable-binary`: the command line, streaming, limits and speed.
5. The same for zlib with gzip.
6. Prove the cost counting. This runs beside 3 to 5, and tells them what their limits may say.
7. Prove the ARM64 translation.

## After this

- A server gives every client an answer in the end ([design note](../audit/server_liveness.md)).
- For valid input, output stays within a stated size, and isn't empty where the format doesn't allow that.

## How we work

Two agents share this. One implements and the other reviews, and the owner decides when they swap. A finding that something is wrong is a success. Nothing is published without the other agent's review.
