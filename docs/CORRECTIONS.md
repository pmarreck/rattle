# Corrections

Some of our commit messages claim more than their changes support. We don't rewrite published history, so the corrections are here. The documents and the site were corrected in place on 2026-12-24, after two reviews.

## Binaries, models and emitters

The theorems are about AnTT models. The emitters in `lab/backend/` are separate programs that no theorem covers. Since these commits, the binary checker also compares the MIR with the binaries, on fixed inputs only.

| Commit | It says | What is true |
|---|---|---|
| `754442e79`, `3de1478b0`, `b3e8543eb` | "AnTT binary translation validator", stages 1 to 3 | It parses the compiler's MIR and runs the binary, separately. It validates no translation |
| `0d5043ecf` | Six runs "on the exact same Rattle MIR" | The runs are not connected to any MIR. The expected results are written by hand |
| `a9942c1ca` | "4-guarantee conjunction" | It works toward four guarantees and doesn't reach them |
| `e8b6dae20` | "Complete Codex vertical slice" | The slice isn't complete. The MIR wasn't compared with a binary |
| `00d42826a` | "emit verified" SIMD | The emitters are tested, not verified. `3a797f7ac` later fixed four wrong instruction constants in the ARM64 model |
| `934cd5d33` | Proves a "compiler-emitted AArch64 backend" | The proofs cover a model of the lowering, and not the emitter |
| `f69ea5454` | "machine-level x86-64 & AArch64 compiler soundness" | The same, and only for the admitted subset |
| `a7894d394` | Proves the SIMD libraries | `3a797f7ac` later called the cost formulas tautological, and `688b4fe6a` added the missing flow of register data |
| `e1aec61eb` | "proved cross-arch SIMD/determinism" | Proved for models |
| `a9c1f59f5`, `78d69a471` | Close the refinement of MIR | `MirStmt` is a small hand-written language. The compiler's MIR isn't converted to it |

## Limits on steps and memory

Until December 24, 2026, our README, the site and the verification matrix called these CPU limits. They limit steps in the compiler's intermediate code. The compiler's check doesn't tie them to processor instructions or time.

`cost` limits are checked, and not proved. The compiler does the counting, and it is trusted.

| Commit | It says | What is true |
|---|---|---|
| `9a6883709` | "certified counting loops, audited O(1) core ... leaves" | The loop rules accepted endless loops. `7f3127044` fixed some. The charges for 187 `core` functions were too low ([details](plan_context/cost/proving_the_count.md#where-we-are)) |
| `7f3127044` | "Addresses every remaining finding" | The next audit found another endless loop that was accepted, and a low charge |
| `c34fcae0a` | "add spec-vacuity gate" | It is one example. It doesn't check our own contracts |
| `5079282f2` | "zlib #![bounded] violation & real Wasm Adler-32 BCE speedup" | The violation is in a hand-written AnTT model. The two loops are hand-written WebAssembly, and not Rattle's output |

## Codecs

| Commit | It says | What is true |
|---|---|---|
| `86e730b76` | "RFC functional equivalence" and "exact O(n) CPU steps" | The header check and the two checksums agree with our local definitions. No contract says which bytes the compressor or decompressors produce. The costs are checked limits |
| `3e9f35374` | "zip-bomb proof" | The contract bounds the length of the result, and trusted counting bounds the work. No contract says which bytes come out |
| `35c366da7` | "complete proved pb3b PrintableBinary crate" | The round trip was proved for single bytes |
| `1f3f7af42` | "exact linear CPU steps" | The round trip for lists is about the AnTT specification, and not the Rattle slice functions. The costs are checked upper limits |
| `3d5baa772` | "Prove pb3b::decode_slice #![total] + #![bounded]" | Termination is proved. The limits are checked |
