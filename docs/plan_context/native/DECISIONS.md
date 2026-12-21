# Which design merits the next experiment?

**Recommendation for evaluation only.** Specify determinism at the linked MIR boundary, preserve opaque object identity and ordered logical charges, and validate one small native artifact per target. Begin with a bounded arena and checked offsets, permit translated pointers inside proved spans, and retain a deterministic small-step interpreter as an independent oracle. This proposal selects an experiment. It changes no fork policy, supported target or accepted syntax. The [paper](SYNTHESIS.md) states the shared contract and the [obligations](OBLIGATIONS.md) specify what would make any option acceptable.

## Compare memory designs under the same tests

Every design must preserve all allowed placements, exact object identity and lifetime, observable values, checks and first failure, and work over the three ABIs. Every one needs source admission, deterministic logical resource rules, loaded-code evidence and host progress. Relative performance remains unmeasured.

| Representation | Placement and MIR observability | Access, identity and failure | Deployment, hot path and decisive evidence |
|---|---|---|---|
| Fixed native map or identical allocation seed | Fixing one address omits permitted placements. Stack, code and allocator choices remain visible | Raw pointers preserve numeric equality within one placement. Reuse, exhaustion and adjacency remain | Easy diagnostic control. Reservation collisions and restricted deployments. Reject as a universal argument |
| Deterministic logical arena and private base | Stable offsets for layout operations. Keep opaque provenance or prove it erasable | One arena needs additional object, slice and lifetime checks. Precheck exact widths. Bump/reset gives simple refusal order | One reserved register plus possible folded addressing and reusable bounds. Test high-bit starts, alignment, capacities and repeated helper calls on all targets |
| Original full pointers, relational proof under arbitrary relocation | No guest address observation except proved invariant operations. Suits code with no logical numeric address API | Direct native operations if every use preserves alias, range and lifetime. Simulate allocation failures independently | Minimal ABI conversion. Larger proof over pointer copies, branches and escape. Prefer if existing verified backends retain arbitrary addresses and can prove the stronger simulation |
| Object or region handle plus private descriptor table | Supports independent backing, sparse growth, many arenas and stable logical locations | Generation and rights checks centralize revocation. Prove descriptor authority, no stale caches and no observable table order | Extra lookup, metadata and invalidation. Hoist across a span only without moving calls. Prefer if reservation or u32 limits bind |
| Flat masked pointer or aligned sandbox alone | Low bits can encode relative position under a congruence. Raw absolute registers remain dangerous | Masking can map a bad index to another live byte. Guards cover only certain boundary crossings | Useful containment layer. Reject as sufficient for Rattle. Revisit after object checks and POC validation [I2](SOURCES.md#i2) [D1](SOURCES.md#d1) |
| Wasm linear memory under a pinned engine | Common bytecode semantics with deterministic profile and controlled imports. Requires Rattle encoding and layout bridge | Object/lifetime and alias rules still needed. Freeze growth, trap, stack, numeric and fuel behavior | Mature portability and useful differential oracle. Adds engine, lowering and installed-code obligations under a native theorem [W1](SOURCES.md#w1) [W2](SOURCES.md#w2) |

**Decision point.** An address that a program can print, hash or compare is a semantic feature. If that feature is required, define a versioned logical address operation and specify equality at one-past and reuse. Prove elaboration to that operation. If unmodified MIR numerical address comparisons remain permitted, the adjacent-object counterexample defeats the universal claim. Reject that program or supply a program-specific invariance proof. A new representation by itself cannot repair it. [R8](SOURCES.md#r8) [C1](SOURCES.md#c1)

## Select the evidence independently of the representation

| Method | Behavior covered | Remaining trust and cost | Condition for adoption |
|---|---|---|---|
| Checked small-step interpreter | Canonical order, traps, effects, exact meter | Implementation, import adapter and hardware still need validation. Baseline execution cost unknown | Use as test oracle once independently checked against MIR. Candidate deployment if native work proves disproportionate |
| SFI plus POC validator | Architectural containment, selected instructions and hidden placement for a particular policy | Decoder, loader, runtime, feature profile, source refinement and portable cost remain. New ABI needs new invariants | Add defense in depth if independently supplied binaries enter scope. Enforce read as well as write and control policy |
| Per-artifact translation validation | Exact accepted program and final bytes under established premises | Requires a trusted model and sound checker or kernel-checked proofs. Missing instructions and layout changes trigger rejection | First choice while the image set is small. Track coverage, rejection reasons and recheck time. [C3](SOURCES.md#c3) [W3](SOURCES.md#w3) |
| Verified compiler and runtime | Reusable translation over all covered inputs | Larger up-front proof of lowering, optimizations, calling conventions, limits and loaders. Hardware and OS contracts persist | Prefer if recurring per-image proofs dominate or the accepted family stabilizes. Generalize validated templates incrementally. [C2](SOURCES.md#c2) |

**What the first comparison changes.** [R11](SOURCES.md#r11) shows the same input can have actual local stores or a six-byte constant return in the linked body. Comparing a private native store trace would reject this optimization even when logical behavior is identical. Keep a live MIR witness, require baseline physical correspondence, and prove explicit erasure and preserved resource behavior on the optimized path. If logical checks cannot be recovered, leave that artifact outside the exact-meter claim. Require a separate caller-visible output fixture for indispensable writes.

A function theorem fits the first trial. A service promise requires admission, entry, runtime, all helper and exit paths and external publication. A process promise additionally requires loader and environment correspondence. A binary sandbox exposed to hostile inputs adds a separate security review, including whether architectural noninterference suffices.

## Reversal criteria

| Provisional choice | Evidence that changes it | Next comparative experiment |
|---|---|---|
| Bounded nonmoving arena, u32 fast path | Live set, fragmentation or reservation conflicts exceed the declared workload envelope | Keep the same logical runs and compare segmented descriptors against a widened index. Include carry into one-past |
| Explicit guards and private native stack | Repeated checks persist after span proofs or private stack authority is hard to verify | Compare proven bounds elimination, guarded arena and relative return tokens under the same aliases, trap prefixes and mutated images. Test guard-size inequality and page ends |
| Register base | Spills or call boundaries dominate measured cost on amd64 | Test GS only on a supported host with nested restoration and carry proofs. Compare with a hoisted full pointer and the original implementation [W4](SOURCES.md#w4) |
| Primitive charges with a scalar fallback | Charge branches dominate or preflight cannot guarantee physical resources | Compare label-based batching and deterministic block rules. A change to the first visible refusal requires a new logical profile |
| Integer fixed-width SIMD only | A workload demonstrates need for other widths, FP or optional features | Require a bit-exact scalar oracle, equivalent fallback, feature gate and cost proof per variant. Unsupported features fall back or fail admission before execution |
| Sequential effects | Real workloads require parallel speedup | Trial two disjoint workers, competing faults and last-quota contention against a serial specification. Revisit allocation and progress even if values agree [P1](SOURCES.md#p1) |
| Per-artifact certificates | New functions repeatedly need new semantic infrastructure or validation rejects routine lowering | Factor common instruction templates, then compare with a verified backend under identical acceptance criteria |

Report tradeoffs per target, pinned build and workload. Compare identical inputs, observable work and budgets. Separate provisioning, loading, validation, steady-state time, trap paths, memory high-water, code size and variance. Counted instructions alone establish none of those measurements.
