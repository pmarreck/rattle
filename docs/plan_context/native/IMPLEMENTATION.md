# Test one live byte before widening admission

Proposal at `21420167a018952b0174808b44517273c9c25876`, 2026-12-21 EST. The amd64 extraction, restriction check and static inspection below were run. The proof and admission changes remain proposals. [SYNTHESIS](SYNTHESIS.md) defines the theorem. Numbers below reference [proof nodes](OBLIGATIONS.md). The first independently useful result is **a MIR proof**, even if actual machine code uses a different representation. Keep that milestone separate from native validation.

## 0. Recover the exact input

Use trusted fixtures on amd64 Linux with the pinned Nix setup in [experiments](../../experiments.md). Check the pin and local changes, read [AGENTS.md](../../../AGENTS.md) and, before writing Rattle or AnTT, the matching [Rattle](../../../skills/rattle/SKILL.md) and [AnTT](../../../skills/antt/SKILL.md) instructions. Check `rattle/build/rattle` and existing tool links before an expensive bootstrap. Keep `antt/`, `rattle/`, `skills/`, `x86-model/`, LICENSE and NOTICE intact. Do not run destructive upstream bootstrap scripts in a working tree.

[lab/determinism/mir/compile](../../../lab/determinism/mir/compile) deletes its temporary file on exit. A digest argument invokes [extract.lua](../../../lab/determinism/mir/extract.lua) with `shared.rt` literals. [./dev mir](../../../dev) runs a child with its own environment. Neither is an extraction interface. The following **Bash procedure** reproduces the pipe with the overlay's actual filter, preserves its refusal control and builds a separate plain stream executable for diagnostic comparison. It follows [flake outputs](../../../flake.nix#L55-L65), [dependencies](../../../nix/mir.nix), [restriction launcher](../../../nix/restriction.nix), [overlay build](../../../lab/determinism/mir/build), [stream main](../../../rattle/compiler/cli/verified/src/main.rt), [backend](../../../rattle/compiler/cli/verified/src/back.rt) and [options](../../../rattle/compiler/cli/verified/src/options.rt). Run from the root on a clean matching snapshot. Use GNU tar, GNU binutils and Bash. The procedure passed as written. A second run reused existing tool outputs as described below. Check statuses before trusting outputs. Leave all diagnostic images nonexecutable.

```bash
set -euo pipefail
set +f
umask 077
git rev-parse HEAD
git status --short
mkdir -p .work
work=$(mktemp -d "$PWD/.work/storage.XXXXXXXX")
printf 'Retaining %s\n' "$work"
driver=$(nix build --no-update-lock-file --max-jobs 1 --cores 2 --no-link --print-out-paths .#rattle)
MIR_BASE=$(nix build --no-update-lock-file --max-jobs 1 --cores 2 --no-link --print-out-paths .#mirDependencies)
export PATH="$driver/bin:$PATH" MIR_BASE
export MIR_CORE="$PWD/rattle/library/core"
mkdir "$work/overlay"
bash lab/determinism/mir/build "$work/overlay"
MIR_FILTER="$work/overlay/filter"
cp lab/determinism/mir/storage.rt "$work/main.rt"
tar --format=ustar --dereference --hard-dereference -cf - -C "$MIR_CORE" src -C "$work" main.rt |
  "$MIR_FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core >"$work/input.mir"
test -s "$work/input.mir"
sha256sum "$work/input.mir" "$work/main.rt" "$MIR_FILTER" "$driver/bin/rattle" >"$work/hashes"

status=0
"$MIR_FILTER" compile --unproved --baseline <"$work/input.mir" \
  >"$work/denied" 2>"$work/refusal" || status=$?
test "$status" = 1
test ! -s "$work/denied"
grep -Fx 'restriction rejected app::main: unsupported statement' "$work/refusal"

args=()
while read -r dep; do
  args+=(--interface "$MIR_BASE/$dep.interface" --codegen-interface "$MIR_BASE/$dep.codegen-interface")
done <"$MIR_BASE/dependencies"
rattle object --baseline --crate-name verified "${args[@]}" --output "$work/plain.object" \
  "$PWD/rattle/compiler/cli/verified/src/main.rt"
rattle link --unproved --crate-name verified --output "$work/plain" \
  "$work/plain.object" "$MIR_BASE"/*.object
chmod +x "$work/plain"
"$work/plain" compile --unproved --baseline <"$work/input.mir" >"$work/baseline.elf"
"$work/plain" compile --unproved -O3 <"$work/input.mir" >"$work/optimized.elf"
for image in "$work/baseline.elf" "$work/optimized.elf"; do
  test -s "$image"
  sha256sum "$image" >>"$work/hashes"
  readelf -aW "$image" >"$image.headers"
  objdump -drw "$image" >"$image.instructions"
done
```

The driver is `rattle`. `MIR_FILTER` must be an actual stream executable. The overlay modifies only the compile path and also denies `-O3` with `restriction requires --baseline`. The plain build reuses the same dependency list, including `mir`, without injecting the policy. If the CLI changes, inspect `nix/mir.nix` and the overlay and match the unmodified dependency closure again. Never route the plain result to a verified output or run an unchecked mutation. Preserve the entire stream including hints for both diagnostic builds. Associate each report with repository and tool pins, hashes, flags and full bytes.

### What the two images contain

On amd64 Linux, 2026-12-21 EST, the full documented procedure passed from 10:33:59 to 10:55:53 (**21m53.786s**) including Nix resolution and I/O wait. There is no evidence of a cold compiler bootstrap. Comparison finished by 10:56:05. All six hashes verified. Byte comparisons across the two runs matched for `main.rt`, `input.mir`, `overlay/filter`, `plain`, `baseline.elf`, `optimized.elf`, empty `denied` and `refusal`.

The overlapping warm run used `driver=$(readlink -f .nix-out/reference)` and `MIR_BASE=$(readlink -f .nix-out/mir-deps)` in place of the two Nix resolution commands. The reference and `.nix-out/rattle` resolved to the same compiler. The rest of the procedure ran unchanged from 10:40:43 to 10:42:38 (**1m55.164s**). Disassembly review finished by 10:42:46. The overlay returned status 1, printed `restriction rejected app::main: unsupported statement` and wrote zero output bytes. The separate unmodified stream executable compiled the **same MIR** twice. Neither generated ELF was executed. All sizes refer to files, except the function sizes below.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| `storage.rt` copied to `main.rt` | 110 | `8b60024e131a168eecc40cf043ae67749da2bfeea33fac0df97968dd64a6a004` |
| Reference driver | 111865824 | `d1f3a4fe775e090cf5aea9930d5a35e694679372661772f3e90e0321d9f6937f` |
| Overlay filter | 37384848 | `e0c6911c31c9d0a9787a6237673e5c366a94e6d3726a7921bc8448fc732ba7c2` |
| `input.mir` | 7837768 | `1af78e8158c195d08a354f03e3ed5b7c7378a89ee7d0bf6dd4d4105f23360db4` |
| `baseline.elf` | 145304 | `3192363801da3fde9c9bfefa9acee64675aedf5924ef0ee72fd1caa3a3269b01` |
| `optimized.elf` | 63408 | `75d5824efb33cf855933fa6d54636d6108510674c001b7edf279b3196ee59ee1` |

Recheck each image with `readelf -sW "$image"` and `objdump -d -Mintel --disassemble=app::main "$image"`. Addresses below are linked virtual addresses. They can change between builds. Reconstruct the symbol and its segment each time.

| Image | Observed `app::main` | What still needs proof |
|---|---|---|
| Baseline | 93 bytes at `0x17000` including UD2 after RET. Saves RBP, computes `rbp−0x70`, compares against r15 and branches with signed JL to `_overflow`. LEA at `0x1701a` forms `rbp−0x68`. Byte stores at `0x1702b` and `0x17041` write 2 and 3 via RDI. MOVZX at `0x17047` reloads through RSI. RET at `0x1705a` | Track both pointer slots and the single live byte. Prove return-link and saved-RBP writes even on early failure. In the positive nonwrapping stack model the guard suggests 8 bytes from CALL + 8 for saved RBP + 112 = **128 bytes** from pre-call SP. This is an inference, with no separate local guard and no correspondence yet to the logical meter |
| `-O3` | Six bytes at `0x3000`, `b8 03 00 00 00 c3`, MOV EAX,3 and RET. No local memory operation or guard | Show the omitted local never escapes and reconstruct its MIR value at proof boundaries. Retain its full logical charge and exact low-budget behavior through a proved check outside the folded body. Still validate the caller and RET |

The differing instructions establish an optimization-sensitive proof obligation, without identifying an exact internal pass or proving either execution. First decode the retained stream and its storage actions. Prove the two paths separately. Add a caller-visible output buffer to exercise a required machine store even with optimization. File sizes and instruction counts are no speed comparison.

## 1. Prove the artifact at MIR before making a new filter

**Nodes 00–04.** Add a separate opt-in fixture package under a new fork-owned path such as `lab/determinism/storage/`. Keep [storage.rt](../../../lab/determinism/mir/storage.rt) and the original [negative check](../../../lab/determinism/mir/check#L21-L40) unchanged. Start with one exact accepted artifact. Use [restrict.rt](../../../lab/determinism/mir/restrict.rt) functions `inspect` and `check` and [Admission.antt](../../../lab/determinism/domain/src/Admission.antt) as boundaries. Any future general mode needs its own transitive acceptance predicate and proof. Do not add a permissive statement wildcard.

Inspect actual MIR with a separate length-aware reader. Reuse [Reader.small, whole, sized](../../../lab/determinism/runs/src/Reader.antt) and [Serialized.reconstruct, full](../../../lab/determinism/runs/src/Serialized.antt) only after verifying their encodings. Locate the application through parsed crate records, independently recover header, entry, type depth, local types, statement order, places, projections, aliases, body flow, calls and cleanup, and prove complete consumption and unambiguous lookup. Check [Relink.matched](../../../lab/determinism/runs/src/Relink.antt) and [Statics](../../../lab/determinism/runs/src/Statics.antt) premises. Prove successful `initial_memory`, no pending TLS cleanup, valid static layout and no hidden calls. Record whether the initializer, mutation and reload survive in MIR. If missing there, find a caller-observable buffer case for the positive store proof. If present only in the baseline image, locate the first changed stage by inspecting intermediate lowering or proving erasure. Missing from both images does not imply absence in serialized MIR.

**Nodes 05–06.** Follow [Expressions.evaluate, store_action, begin_storage, end_storage](../../../rattle/logic/semantics/denotation/src/Expressions.antt) and [Denotation.run_statement](../../../rattle/logic/semantics/denotation/src/Denotation.antt#L208-L223). Derive the actual layout and pointer tags. At one valid running world construct two different legal `MemoryChoice` addresses for the **same** `plain (allocate_stack …)` request. Exhibit alignment, nonzero start, strict end, disjointness and successful world evolution for each. A different static `Placement` alone could vary nothing. Generalize to every valid dynamic choice while proving extendibility at later funded steps.

Use [Memory.perform_memory](../../../rattle/third_party/minirust/logic/semantics/memory/src/Memory.antt) and [World.perform_plain](../../../rattle/logic/semantics/machine/src/World.antt#L133-L143) through `StepBy.performs`. Prove [History.sees_conflicts and record_access](../../../rattle/logic/semantics/machine/src/History.antt#L101-L119) by induction on the sole thread's view covering all earlier plain accesses. Allocation and free count as writes. The access log omits the written byte value. Carry an independent memory witness at initialization, immediately after change and at reload **before free**. Prove uninitialized → 2 → 3, valid dereference of that one live block, same-byte reload 3, every neighbor preserved, storage release and no stale authority. Preserve the witness across cleanup and halt in a path predicate. Do not append a public event to the expected empty event list.

## 2. Derive the first refusal from that same path

**Nodes 07–10.** Use a proposed logical byte meter for the experiment. Disallow `with_witness` and prove [Tables.builds_tables and late_method](../../../rattle/logic/semantics/denotation/src/Tables.antt#L22-L34) inactive. Check both generic parameter count and term-list length. After witness extraction `with_witness` reserves tables even before deciding scope entry. `total_size` sums instantiated sizes without padding. Prove absence of `for_tables`, `for_scope`, `end_of_scope`, TLS, maps and spawns in this first path. Prologue reserves a frame. Storage uses `allocate_stack` directly. [R10](SOURCES.md#r10)

| Upstream point | Policy with cursor c, limit Q initially fixed, c initially zero |
|---|---|
| `moves (reserves for_frame …)` | Demand `u=c+1` bookkeeping byte. Save c and set c to u exactly when `u≤Q` |
| `performs` for plain `allocate_stack L h` | Demand `u=c+((−c) mod h)+L` in naturals with positive h and nonnegative padding. Require valid address choice, successful memory and history, save c and set c to u when funded |
| `exhausts` at either push | Allowed iff `Q<u`. Halt `aborted stack_overflow` with the current trace, no extra mutation or unwind. Retain old c, logical site and occurrence as ghost data |
| Successful plain `free_stack` | Restore the saved storage cursor only after matching owner and successful free. Enforce nesting |
| [ThreadStep.returns](../../../rattle/logic/semantics/machine/src/Thread.antt) | Restore the saved frame cursor, including main returning to its initial `pure` continuation. Final `halts` pops nothing |
| Ordinary transitions, pauses and other choices | Preserve charge state, restrict actual operations to the proved set and rule out fault, spurious refusal, unaccounted progress or hidden side effects |

At each reachable push show both directions. Shortage excludes successful moves and performs. Funding excludes `exhausts` and admits a valid successful continuation. Fix all other limits high enough. On the decoded funded path compute `T=max u`. Test 0, every distinct push threshold and just below and above it. At `T−1` record the first push whose demand reaches T, with its exact prefix and pre-push cursor. With one frame then one u8 allocation of alignment one, T would be 2 and Q=1 would refuse allocation after frame entry. Keep this conditional until decoding. No reuse of 320, 32 or 288.

Replace the unchanged-world assumption in [Cutoff.forecast, Knows, realize, turn](../../../lab/determinism/runs/src/Cutoff.antt) with a relation over changing world, sole thread, continuation stack, live-byte witnesses and quota. Prove funded and short path existence, uniqueness over **all** metered halts, prefix safety, no deadlock and fair termination with a decreasing bound on active work. Compare `returned 3` and empty application events on success. Mirror [Agreement.Matches](../../../lab/determinism/runs/src/Agreement.antt) with the stronger observations. A wrong answer returning 3 but skipping the store must fail the MIR witness. A native erasure may be valid with a separate proof.

## 3. Cross each native boundary once

**Nodes 11–14 and 16–17.** Trace the actual baseline result from the linked entry through the installed routine, runtime, trap and exit. [Baseline placing and place_storage](../../../rattle/compiler/backend/codegen/baseline/src/statement/storage.rt#L114-L161) can place a scalar in an eight-byte fixed temporary via LEA without its own dynamic guard. The logical u8 costs one byte here. An unchanged frame guard can miss the logical refusal. Require explicit instrumentation or prove equivalent preflight recovering the same site, cursor, events and earlier effects. If neither is established, restrict the claim to the proved budgets. Inspect for folding across both optimization paths and treat refusal to certify an unproved path as the correct behavior.

Follow [Decode](../../../lab/determinism/runs/src/Decode.antt), [X64](../../../lab/determinism/runs/src/X64.antt), [Startup](../../../lab/determinism/runs/src/Startup.antt), [stack probes](../../../lab/determinism/mir/stack) and [launch](../transport/launch.md) for the amd64 structure. Distinguish a literal function theorem, a post-link check, a loader assumption and a verified loader relation. Extend the proof to byte-addressable memory and actual access footprints, preserve non-owner bytes and checked returns, and validate all relevant guards, fixups and segment permissions. Vary code, object and private stack addresses independently. Prove accessible backing even on refusing paths.

Next repeat with [ARM checker](../../../lab/arm64/check), [Stack](../../../lab/arm64/src/Stack.antt) and [Bridge](../../../lab/arm64/src/Bridge.antt) as precedents. Supply actual entry, ordinary return conventions, valid caller, wrapper, base preservation and loaded memory for ELF/Linux and Mach-O/macOS separately. Keep x18 free on both. Compare the same logical labels across all three installations. A handwritten ARM leaf supplies one artifact, without proving code generation for general MIR.

**Node 15.** Add a two-read, one-write 16-byte API. Derive operand addresses from MIR and compare snapshot XOR with a scalar oracle. Adapt the [amd64 register result](../../../lab/metal/amd64/src/Contract.antt) through a proved memory adapter or check an actual memory implementation. Connect [ARM reads and write](../../../lab/arm64/src/Machine.antt) to live buffers, then [typed contract](../../../lab/arm64/src/Contract.antt) and common [value proof](../../../lab/determinism/domain/src/Refine.antt). Start disjoint, then vary overlap only for defined snapshot semantics. Prove fallback and dispatch, followed by scalar tails, exact fuel and ordered faults. [R9](SOURCES.md#r9)

**Nodes 18–19.** Compose witnesses and universal simulations, archive statements and unresolved trusted layers per artifact. Factor out reusable soundness lemmas only after a second artifact. Expand one semantic feature at a time. A source-level claim or deployment availability requires the additional bridge. Keep a separate admission test for every feature.

## 4. Make false positives fail

Require the intended rejection reason, theorem or oracle difference. A syntax error in a mutation is inadequate. Validate negative images offline without executing them. Use only trusted positive harnesses for runtime tests.

| Axis | Positive coverage | Required negative or differential control |
|---|---|---|
| Reader and policy | Exact full stream, independent entry and reachable IDs, both branches | Shadowed entry, trailing byte, truncated nested record, stale digest, unsupported helper, pointer escape or copy of padding |
| Live change | Same 2→3 mutation at distinct valid addresses, fixed-address value change 3→4 with new oracle | Return 3 while leaving 2, change a neighbor and still return 3, wrong-block load, post-free read, stale handle on reuse |
| Quota | Exact and adjacent limits, funded and short witnesses, all prefixes | Fold away logical charge, double count a fixed slot, shift by one byte, report the wrong failure site with empty events or unwind its ledger |
| Native image | Actual installed spans, mapping rights, valid dispatch, correct loader slides | Change decoder length, displacement, branch, guard, base, width, return target, fixup or linked instruction byte. Mutate the model independently |
| Numeric boundaries | 0, `2³¹`, max u32, last valid start, one-past, zero size, holes, over-alignment | Truncated carry, wrong sign extension, masked index, misaligned source, one-byte page crossing. Use symbolic boundary proofs when large mappings are impractical |
| SIMD | All tail lengths 0–15, exact 16 and 17, all alignments, disjoint/in-place/shifted, guard pages and canaries | Overread after masked result, wrong second input, changed lane, canary corruption, two failing lanes, early batch exhaustion before a valid scalar write |
| Environment | Feature off or unknown, independent register fills, equal and varied inputs, repeated OS launches | Unavailable specialized variant selected, leaked host value, interrupted admission mislabeled as guest failure, unexpected reentry or event |

Record full normalized observations, expected and actual write sets, peak resources and trust assumptions. Repeat at multiple placements and budgets. A passed test can challenge a model assumption. A theorem still needs complete coverage and correspondence.

## 5. Regression and estimation

For existing checks on amd64 use `./dev domain`, `./dev runs`, `./dev mir`, `./dev simd` and `./dev metal "$WORK/rattle/bazel-bin/packed/packed"` with WORK from the printed Verdict workspace of `./test`. On each ARM host run `nix build .#antt` and `./test`. Use `./test` on amd64 for full acceptance too. The current suite preserves the old storage refusal. A new opt-in check must be added separately to fork-owned launchers and the appropriate Nix fileset, with independent caches, before claiming integrated coverage. Report verdict axioms, kernel settings, expected negative controls and which binaries were inspected versus executed. See [experiments](../../experiments.md) and [R6](SOURCES.md#r6).

Provisional one-agent estimates below are **incremental work**, including focused trials and diagnosis with warm tools. Waiting for full suites, hardware access, cold builds and independent reviews is separate. No commitment to a solved proof or to universal compiler coverage follows. Stop and re-estimate when the evidence changes.

| Milestone | Work and sub-estimates | Revise after |
|---|---|---|
| Recovery | Original 20–55 min including MIR shape. Warm capture, refusal and both compilations took 1m55s, inspection another ~8 s. Allow 3–10 min for warm repeats (1–4 capture, 1–3 comparisons, 1–3 review). With normal Nix resolution the procedure took 21m54s. Allow 20–40 min elapsed under similar I/O conditions, excluding cold bootstrap | First changed digest or ABI. Actual MIR decoding remains in the next row |
| MIR reader and link | 45–150 min. 15–45 encoding, 15–60 typing and lookup, 15–45 controls | First exact reconstruction and initialization witness |
| Live memory proof | 2–8 h. 0.5–2 placement, 1–4 history and byte updates, 0.5–2 cleanup | First paid allocation and first checked reload |
| Metered MIR agreement | 2–8 h. 0.5–2 policy, 1–4 existence/uniqueness/progress, 0.5–2 controls | First failing push and changed-value theorem |
| amd64 baseline | Keep original 3–12 h. 1–3 decode, 1–5 memory/charge simulation, 1–4 ABI and offline controls | First guard proof and validated byte reload. Revisit the inferred 128-byte bound |
| amd64 folded body | Add 1–6 h. 0.25–1 decode/return, 0.5–3 erasure and logical precheck, 0.25–2 controls | First certified short refusal outside the six-byte function. Reprice if a wrapper or new backend is required |
| ARM function, two ABIs | 3–14 h. 1–4 instruction model, 1–6 simulation, 1–4 wrappers and controls | First ELF return, then first Mach-O divergence or match |
| SIMD ABI trial | 3–16 h. 1–4 adapter and footprints, 1–6 value/alias proof, 1–6 tails and controls | First disjoint 16-byte result, then first shifted alias and competing fault |
| Process and generalization study | 4–16 h **scoping only**. 1–4 loader contracts, 1–4 semantics inventory, 2–8 initial certificate feasibility | First relocation proof and whole-entry witness. Estimate the full research program only then |

The [transport](../transport/results.md) and [launch](../transport/launch.md) suites took 31m35s and 37m17s on warm amd64, with the latter ARM suites about 79s and 87s. Allow **30–60 min per fresh amd64 acceptance** and **2–10 min per ready ARM host**, plus separately timed new checks and builds. Historical cold compiler stages took over six hours total. See [earlier estimates](../estimates.md) for the order of magnitude of general backend research. Log start, first falsification, stop, active work, waits, changed premises and revised range independently. The fast scalar proofs reused existing encodings. They give no reliable rate for a new memory or loader model.

**Cold-reader check, 2026-12-21 EST.** A reviewer reading only [RESUME](RESUME.md) and [SYNTHESIS](SYNTHESIS.md) recovered the target theorem, proof dependencies, placement and shortfall test. The review identified ambiguity in meter units, folding stage and the MIR/native milestone boundary. The paper now specifies these and this annex supplies the extraction procedure. This checks context recovery only.

### Research timing against the initial estimate

Work began at 10:02:41 EST on 2026-12-21. Intervals overlap and should not be added.

| Work | Estimate | Observed interval |
|---|---|---|
| Research including setup | 10–20 min | First three audits by 10:13, about 10 min |
| Writing | 10–25 min | 10:14–10:33, about 19 min |
| Blind review and corrections | 5–15 min | 10:21–10:33 during writing, about 12 min |
| Supplemental compiler checks | Added during review | 10:33:59–10:56:05 including comparison, overlapping the warm run and documentation revision |

The documented procedure creates its own working directory. No retained scratch artifact or prior conversation is needed to reproduce the check.
