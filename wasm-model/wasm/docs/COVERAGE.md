# What the model covers

This file lists what the core wasm32 model implements, what it deliberately
skips, and the measured results against the official spec test suite. The claim
and its assumptions are in [CLAIM.md](CLAIM.md).

## Modeled features

| Area | Covered |
|---|---|
| Binary format | Sections 0 through 11, including custom sections, type, import, function, table, memory, global, export, start, element, code, and data sections |
| Binary encodings | Strict LEB128 (unsigned and signed, with length and unused-bit checks) and strict UTF-8 for names |
| Memory | Single linear memory with 64 KiB pages, up to 65536 pages (4 GiB), bounds-checked loads, stores, and `memory.size`/`memory.grow` |
| Tables | Single `funcref` table, active element segments, and `call_indirect` type and bounds checks |
| Control flow | `block`, `loop`, `if`/`else`, `br`, `br_if`, `br_table`, `return`, `call`, `unreachable`, `nop`, with multi-value block types |
| Integer operations | `i32` and `i64` MVP arithmetic, bitwise, shift, rotate, division, remainder, comparisons, integer wrap/extend conversions, and sign-extension operators `0xC0` through `0xC4` |
| Floating-point storage | Bit-exact `f32`/`f64` constants, loads, stores, `abs`, `neg`, `copysign`, and reinterpretation |
| Locals and globals | Locals, mutable and immutable globals, and constant initializers using constants or previously imported globals |
| Instantiation | Import matching, export resolution, sequential Wasm 2.0 active element and data initialization, and start functions |
| Imports and exports | Function, table, memory, and global imports and exports, with limits matching and type checks |

The executable semantics is deterministic and single-threaded. Instantiation
applies active element and data segments in order and persists earlier writes
when a later segment or the start function traps.

## Deliberately out of scope

| Proposal or feature | Reason it is skipped |
|---|---|
| IEEE-754 floating-point arithmetic, comparisons, and conversions | The model keeps only bit-exact float storage and bit operations; numeric float semantics are outside this cut |
| SIMD (`v128`) and relaxed SIMD | Post-MVP proposals and vector types are outside the core subset |
| Reference types, `externref`, and `table.*` | Post-MVP reference-type operations are outside the single-`funcref`-table core model |
| Bulk memory (`0xFC` prefix) | `memory.copy`, `memory.fill`, `memory.init`, and related operations are a post-MVP proposal |
| Multiple memories and multiple tables | The model covers one memory and one table, as used by the first wasm32 target |
| GC, typed function references, subtyping, and table initializers | Post-MVP type-system proposals are outside this cut |
| Tail calls | Post-MVP proposal |
| Exception handling | Post-MVP proposal |
| Memory64 and table64 | The model is wasm32 only |
| Threads and shared memory | Single-threaded first; shared memory has its own memory model and is out of scope |
| Extended constant expressions | Post-MVP proposal |
| Non-imported `global.get` in constant expressions | The model accepts only constants and imported globals in initializers |
| WAT text-format `assert_malformed` | The model decodes binary modules, not the WAT text lexer |

Any test that touches one of these features or another post-MVP script command
is outside the model.

## No test-suite results here

This model was imported from [Open Rattle](https://github.com/openrattleorg/rattle). Its harness and runner for the official `WebAssembly/testsuite` are not included, so we have not measured the model against that suite. The figures that stood here were that project's. In this repository only the `WasmTest` theorems check the model.
