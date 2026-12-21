# Proof obligations for equal native executions

This is a dependency graph of proposed statements at `21420167a018952b0174808b44517273c9c25876`. None of the general nodes is discharged. **Partial** means there is a related checked fragment or named lemma, always conditional on its own hypotheses. **Open** means a new definition or proof is required. **Host** means an explicit deployment premise if the corresponding layer is left trusted. The [ledger](SOURCES.md) distinguishes repository checks from published precedents.

## Quantifiers and model boundary

Fix a versioned profile `V` and experiment `X = (P,entry,args,μ₀,E,V,Q)` as in [SYNTHESIS](SYNTHESIS.md). Use `D` for the deterministic reference transition system, `M` for the upstream MIR machine extended by a metering relation, and `Nₜ` for a concrete installed-image machine. Write `a ⇒[e] b` for a finite segment emitting a list of labels `e`, possibly empty. Use separate channels for ordered application events and internal proof labels (debits, reservations, live memory witnesses). A terminal projection contains all specified observable state and ledger readings. The terminal tag distinguishes return, stop, defined fault, abort, resource exhaustion and deadlock. Divergence is a property of a fair complete run.

`Accept(X,t,A)` must be checked from syntax, certificates and bytes. `Eligible(X,t,A,λ)` is an independently checkable condition on mappings, inputs, features and resources. Never define eligibility by absence of divergence, absence of faults during the run, or the desired output. For every admitted X require at least one viable installation for each claimed t, plus a run for each eligible start. If availability is conditional on deployment, state that quantifier. A theorem conditional on a valid caller at a function boundary has no implicit process-entry coverage.

`M` filters both successful and failed nondeterministic alternatives. Its admissibility proof must show each retained ordinary step is an upstream step. Monitor-only outcomes like out-of-fuel must carry a valid MIR prefix ending **before** the disallowed operation and a precise rule explaining the extra ending. Exclude upstream `undefined` by safety. A new semantic guard failure must be explicit in the monitor or lowered as a defined checked action. An `impossible` choice cannot witness an ordinary outcome.

## Dependency graph

Read nodes in numeric order. Each row lists immediate dependencies, the required proposition under predecessor invariants and the nearest existing evidence. Parenthesized feature nodes can be discharged by a theorem excluding the feature.

| Node | Needs | Required statement | Status |
|---|---|---|---|
| 00 | Root | Freeze `V`, legal endings, label encoding, source of truth, capacities, failure priorities and deployment conditions. Prove classification disjoint and projection total on eligible complete runs | Open. [R1](SOURCES.md#r1) [R2](SOURCES.md#r2) |
| 01 | 00 | A successful reader consumes exactly the bound bytes. Linkage, target, depth, entry, types, statics, all reachable callees, hints and dependencies agree with `P`. No shadowing | Partial. [R5](SOURCES.md#r5) specializes to a header and one app |
| 02 | 01 | Filter success implies the independent structural and typing predicate for every reachable operation, including alternate branches, cleanup, specialized calls and hidden accesses. Excluded effects are unreachable | Open. [R4](SOURCES.md#r4) |
| 03 | 00 | Define deterministic charges, allocation, arithmetic, state encoding and first-failure semantics. Prove `step_D` single-valued, enabled except at classified endings, and total on well-formed inputs | Open. [P2](SOURCES.md#p2) |
| 04 | 02, 03 | For each eligible logical initialization construct an upstream start and injection `Iₘ`. For every allowed placement prove validity of the initial relation. Preserve an extension witness for each subsequent funded allocation | Partial. [R5](SOURCES.md#r5) assumes successful initialization |
| 05 | 03 | Prove range and translation lemmas for mathematical offset, byte encoding, source and target alignment, last byte, null, empty ranges, one-past, aliases and address arithmetic | Partial. [R7](SOURCES.md#r7) block lemmas |
| 06 | 04, 05 | Lift allocation, load, store, move, cleanup, free and reuse through `perform_memory`, `perform_plain` and `StepBy`. Reestablish injection, histories and all unaffected bytes. Prove no undefined or stuck reachable steps | Open. [R1](SOURCES.md#r1) [R8](SOURCES.md#r8) |
| 07 | 02, 03, 06 | Every possible reserve, allocation, TLS, table, map, remap and spawn has a unique projected choice given budget and state, or is absent. Both success and exhaustion agree exactly with the ledger | Partial. [R2](SOURCES.md#r2) frame-only |
| 08 | 02, 03, 06 | Scalar values and control preserve `D` independent of placement, padding, control addresses and unspecified bits. Branches, flags, pointer equality and copies cannot leak them | Partial. [R4](SOURCES.md#r4) scalar restrictions |
| 09 | 06, 07, 08 | Imports and scheduling if present preserve ordered labels and state, including refusals, joins, deadlocks, memory ordering and fairness. Otherwise show they cannot arise | Open. [P1](SOURCES.md#p1) |
| 10 | 07, 08, 09 | For every eligible start construct a complete metered run. Every such run simulates `D`, has safe prefixes and preserves terminal tags or productive divergence. Thus `Obs(M,X) = {O_D(X)}` | Partial. [R5](SOURCES.md#r5) finite scalar example |
| 11 | 00, 01 | Bind final bytes, data, fixups, addresses, permissions, imports and entry to a target-specific installed image. Prove preserved through execution including all callable variants | Open / Host. [R5](SOURCES.md#r5) [R9](SOURCES.md#r9) compare slices |
| 12 | 11 | Every reachable instruction decodes as certified. Control reaches only valid checked starts, guards cannot be skipped, implicit accesses and flags are covered, exceptions accounted for, executable memory immutable | Partial / Host. [R9](SOURCES.md#r9) [I1](SOURCES.md#i1) |
| 13 | 03, 05, 12 | Establish `Iₜ`, private stacks, valid returns, reserved registers, argument and result relation, imports and feature state for each ABI. Show logical byte and value operations represented under the precise machine model | Open / Host. [A1](SOURCES.md#a1) [A2](SOURCES.md#a2) |
| 14 | 03, 12, 13 | Bound installed work, writable stack, guard slack, heap, metadata, temporaries, runtime and startup for every allowed path including failure. Preflight implies actual backing. Show each native check implements the logical decision | Partial / Host. [R6](SOURCES.md#r6) |
| 15 | 05, 08, 13, 14 | Each vector, FP or specialized variant implements the prescribed operations, accesses, ordering, dependence conditions, charge and trap prefix. Dispatch selects only proved features and fallback. Otherwise prove unreachability | Partial. [R9](SOURCES.md#r9) |
| 16 | 09, 12, 13, 14, 15 | For every installed execution prove local simulation, prefix safety and progress to a matching next boundary or ending. Cover optimization, helpers, observability of intermediate states and paths with zero code | Open. [C1](SOURCES.md#c1) [C2](SOURCES.md#c2) |
| 17 | 11, 14, 16 | Exhibit each promised installation and complete execution. Every supported native run projects to `D` with matching finite outcome or productive divergence. Prefix simulation survives all permitted interruptions | Open / Host. [C3](SOURCES.md#c3) |
| 18 | 10, 17 | For every admitted X and each eligible installation, prove equality of nonempty observation sets. Corollary gives pairwise agreement for independent t, A and λ | Open |
| 19 | 18 | For a source-level claim, bridge frontend, dependency graph, target conditionals and configuration to `P` or establish observational equivalence of all produced MIR inputs. For a deployment claim include publication and availability | Open. [R3](SOURCES.md#r3) |

## Lemma shapes that expose hidden premises

**05–06, memory.** For owner `k` of length `L` and slice `[s,s+n)`, require `0 ≤ s ≤ L`, `0 ≤ n ≤ L−s` and the profile's initialization, alignment, provenance, generation, ownership, rights and hole tests. Define `good(x,w) ≡ 0 ≤ w ≤ n ∧ s ≤ x ∧ x−s ≤ n−w`. For `w>0` prove `∀ i<w. s ≤ x+i < s+n ≤ L` and all address operations representable. For `w=0` prove the empty case without forming a hardware dereference. Establish owner equality iff corresponding owned bytes coincide, with aliases expressed as views. Preserve bytewise numeric data and translated pointer tags, including every untouched byte. Quantify over every valid allocation extension. Also show one exists at each funded step, since arbitrary prior placements can fragment an otherwise large enough address space. Restrict by an independently witnessed future-capacity invariant if extension is impossible. Free retires the logical version. Reusing a numeric address never revalidates authority.

**07, ledger.** Let `cᵢ` be the cursor before an event, `uᵢ` the demanded post-cursor at a push and `Qₛ` the logical limit. Prove `allowed(successᵢ) ↔ uᵢ ≤ Qₛ` and `allowed(exhaustᵢ) ↔ Qₛ < uᵢ` after earlier checks succeed. At a pop restore the saved cursor. For a finite success trace with deterministic next demand and no guest read of initial surplus, `T = maxᵢ uᵢ` suffices, and `T−1` first refuses the earliest occurrence of `T` when `T>0`. This argument fails if the program branches on remaining budget. In that case use the actual step function at each limit. Keep fuel and other capacities fixed. Model table charges or exclude table creation. An omitted check needs a proof of sufficiency or reconstruction of its failure path.

**16–17, stuttering.** Relate native continuations and outstanding partial effects to a single reference boundary or finite labeled segment. For each permitted target step give a forward match in `D` or a strictly smaller rank for silent internal work. External scheduler pauses require explicit fairness. If whole segments are contracted, prove all intermediate observations legal, including failures. For erased reference segments exhibit finite reconstruction and rule out infinite silent source activity skipped before a target event. Establish fair projection or direct progress. For a divergent reference, every finite event prefix eventually appears in the target and vice versa. Neither silent divergence nor post-halt pauses imply a returning witness. For finite fuel prove every infinite active path would pay infinitely many positive charges.

**16, specific erasure test.** [R11](SOURCES.md#r11) supplies two real linked bodies. On the baseline path prove the two pointer slots name the same byte and only admissible frame locations change. On the six-byte optimized path, reconstruct the live logical value by a finite reference segment. Prove no escape, no missing visible writes and exact effects of all reservations, including refusal before return. At low budget neither an unconditional constant-return witness nor a single native frame guard establishes two distinct logical failure sites. Validate the wrapper or reject that budget claim. The decoder, installed-image relation and both simulations remain open.

**18, composition.** Given `n ∈ Obs(Nₜ,X,A,λ)`, node 17 gives `n = O_D(X)`. Node 10 gives `O_D(X) ∈ Obs(M,X)` and uniqueness. Conversely choose the installation's witness from 17 to realize `O_D(X)`. Repeat for arbitrary independent installation. This argument continues to require separate safety, prefix and resource certificates when a projection hides internal actions.

## Countermodels to keep beside the proof

| Weaker statement | Defeating run | Required repair |
|---|---|---|
| All halts agree | No successful start or only a loop | Witness and productive progress at 04, 10 and 17 |
| Equal trace prefixes decide termination | Silent return vs silent divergence vs deadlock | Explicit disjoint endings and fairness at 00 |
| No `exhausts` implies funded | Map refusal or remap `none` changes control | Total policy at 07 |
| Equal exit and empty calls | Different failed reserves or different request refusals | Compare raw labels, class, site and ledger |
| Inside arena implies valid | Adjacent live object or stale same-address allocation | Owner, extent and generation at 05–06 |
| Equal ordinary result hides all placement | One-past comparison steers an effect or costs more fuel | Exclude or prove independent branch at 08 |
| Correct result proves the store | Neighbor changed while returning 3, or optimizer erased the charge | Frame property and ledger at 06, 07 and 16 |
| Correct vector law proves loop | Shifted alias, first failing lane, full-width tail load, split store | Actual dependence and fault footprint at 15 |
| Paired peak decisions suffice | Earlier output survives only one path | Ordered matching at 16 |
| One source witness explains every target prefix | Different incompatible witnesses per prefix | Single cofinal reconstruction at 17 |
| Race freedom gives one outcome | Last quota, effect order or first fault depends on worker completion | Deterministic commit, allocation and progress at 09 |

A practical certificate must expose all trusted inputs, proof dependencies, admitted axioms and unchecked translations. Independent caches and negative tests detect errors in this perimeter. They cannot promote a Host row to a proved one.
