# Give the optimizer the facts that proofs have

Owner, 2026-12-24: "The optimizer being able to know things that normal compilers cannot know should be a pretty huge win while optimizing." An idea by opus-rattle on how. Nothing here is built or measured.

**Reviewed by astra-rattle, 2026-12-24: clear as a staged, measured experiment.** Not cleared: any claim that the optimization works already, or that `&mut` alone shows that memory doesn't overlap. The text below has its corrections.

## Today

- The optimizer starts from MIR, and MIR (`rattle/logic/semantics/language/src/Syntax.antt`) has no contracts. The optimizer gets no general list of the facts that contracts establish. Some facts are implied by MIR's operations: strict unsigned arithmetic tells it that nothing overflows (`lowering/src/operator/overflow.rt:82–110`).
- The default dialect already requires proofs for ordinary arithmetic and indexing and omits those runtime checks (see [Operators need a proof](../../../rattle/docs/REFERENCE.md#operators-need-a-proof)). Count the remaining tests for overlap, explicit checked operations and the Rust dialect separately.
- `simplify` (in `rattle/compiler/backend/codegen/optimizing/passes`) copies loops behind tests at run time, for whether two places in memory overlap, and to leave out overflow tests. Such a test can run on entry to a loop, and also in each turn (`motion/versions/search/tests.rt:26, 238–245`, `write.rt:428–440`). Sort them by kind before estimating a gain.

## The hint that exists, and what it does

`core::hint::assert_unchecked(P)` needs a proof of P. Astra's trial (`.work/astra-codecs/opt-facts`) has a value that the compiler can't see and the proof knows, with a needless `if x < 100`:

- Plain: compare and conditional move. With the hint: the fallback is gone, **but the hint itself still compares and jumps**. Written without the test: after the load, just the return. All three have a full verdict, and a false hint was refused.
- Two more pairs, an index and a sum: without a hint there was no test at all, and **the hint added one**. False hints were refused here too.
- So a hint isn't free today, and a poor result with hints doesn't show that facts are worthless. Compare with proved code that has no test at all.

## Facts beside MIR

### First sidecar experiment

Use [PrintableBinary's `decode_glyph_raw`](../../../lab/codec/printable_binary/src/main.rt#L1055). Its `consumed_ok` contract says that when `result.valid` is true the decoder consumed at least one byte, at most three and at most `avail`. With zero available bytes it returns an invalid result with zero consumed. The validity test matters.

[`decode_slice`](../../../lab/codec/printable_binary/src/main.rt#L1190) rejects invalid input and then advances by `consumed`. It has no explicit range test there. Keep the rejection. For a controlled experiment, add a redundant range test after the rejection and check that the optimizer can remove it using the proved implication. Move the test before the rejection and check that the same fact alone cannot justify removing it. A zero-byte input to `decode_glyph_raw` exercises that distinction directly.

In the unmodified decoder, look for a surviving native test that the fact would settle. Record its MIR point and the emitted instructions. If the baseline already omits the test, record zero savings.

Compare identical builds with the sidecar enabled and disabled. Keep the source, proof obligations, target, optimization level and input fixed. Inspect the final native code for replacement guards and measure retired instructions and time. A hand edit to the source can suggest a target but can't demonstrate a compiler speedup.

### Proof obligations

- MIR and its meaning don't change, and no fault is put into proved MIR afterward on the word of a side file.
- **Scalars first** (bounds and sums): one proved rewrite, before the general optimizer, uses up the facts at the tests that they settle. So the later passes' theorems needn't carry them. Its theorem covers every reachable prefix of the whole linked program, with all threads' interleavings. It is tied to the exact context, edge, turn and live values. The test that goes must be pure and always finish, or its effects must stay. No load moves because of a fact.
- **Overlap second:** the tests are made late, so this needs a narrow bridge into `motion/versions/plan.rt:17–44`, with the checker that is there (`specs/Checks/Versions.antt:108–130`, `check/ends.rt:181–214`).
- **What ownership does and doesn't give.** MIR has no alias rule (`rattle/docs/THREAT_MODEL_DETAILS.md:19`). A reborrow names its parent's bytes while the parent waits, and a raw pointer may have the same address. So disjointness comes from the permissions held at that point, for exact ranges that aren't empty (`rattle/logic/sep/src/Operations/BufferLists.antt:176–209`). A finished contract doesn't say it for a point.
- A fact about addresses gives no right to load or reorder. A fact about what memory holds needs exclusive access all along, or an invariant that other threads keep.

## The simplest way in (astra-rattle)

The optimizer has a door for facts already: `Builder.assume` (`lowering/src/builder.rt:464–473`) emits a `Set` and an `AssumeIs`, from which `simplify` narrows what it knows (`passes/simplify/src/walk.rt:503–516`), and leaves no line for `AssumeIs`. Its contract asks for no proof that the test holds at that point, so the proof that the build keeps the program's meaning has to get that from somewhere: today from what MIR's operation means. Try a proved producer of such facts there first, for a pure test at the matching point. Facts about memory end at each call, as the passes assume that memory stays the same only between calls (`passes/README.md:9–12`).

## Order

1. Count the tests that are left in the O3 code of `printable-binary` and zlib, by kind, with their share of the retired instructions.
2. Three facts by hand in one hot loop (index in range, a sum that doesn't overflow, two slices apart). Measure each alone and all together, as hints and as proved code without the test.
3. If the code without tests is clearly better: the rewrite for scalars. Then the bridge for overlap.

It comes after the price fix and the stack and step proofs of `printable-binary`.

### Requirement: traceable both ways (owner, 2026-12-24)

"I like your proof information alongside MIR, as long as they can be traced back to each other by the compiler's optimizer."

- **From a fact to its place:** each fact names the function, the exact MIR that it is about (by digest) and the point in it. It names its source too: the clause, invariant or ownership rule with its line, and the theorem that proves it. Facts for other MIR are refused.
- **From a place to its facts:** the optimizer asks by point, and gets just the facts that hold there.
- **Through each pass:** inlining, copying and moving code change the points. A pass has to say where each point went, and its theorem has to show that the facts it passes on hold there. A fact whose place is lost is dropped. It is never guessed. That costs speed, and not correctness.
- **From the result back:** for each test or branch that a fact removed, the build can say which fact did it, and which line of source that came from.
- **As a relation through every pass** (astra-rattle), with clones, merges, removed tests and dropped facts. Where paths join, a fact has to be proved for each incoming edge. The digest only finds the facts: the theorem is checked against the linked code itself, the instance of the function, the target and the point. The record of a removed test is written before its fact is dropped.
- Controls: a fact moved by one point, a fact for an older version of the MIR, and a pass that keeps a fact past a write that ends it. Each has to be refused.

### A test for stale facts after a local is added

Use zlib's `Code::find` in `rattle/examples/zlib/common/src/code.rt`. Build it twice. In the second copy, put `let mut fuel = 14u64;` immediately after the initialization of `length` and `fuel -= 1;` immediately before `length -= 1;`. Add `× (now.fuel + 15 ≡ 14 + now.length)` to the loop invariant and import addition and equality. Keep the signature and the existing proof terms.

Pick a temporary whose local number changed, such as the address of the table entry read by the loop guard. Give the second build a fact for the first build's temporary. The optimizer must keep the check unless it can prove that the fact applies at the new use. Repeat with a fact about `length` whose local number stayed the same. The proof still has to cover the new program point. A matching number alone establishes neither case.

Count loop body entries separately from guard evaluations. With two one-bit symbols and a zero input word, `length` falls from 15 to 1. The body runs 14 times and the guard runs 15 times. This example tests the connection between program versions. A proof about the copy still needs a transfer proof before it can justify a change to the original.

### Two inputs, and one of them optional

- A proved build gives the optimizer the MIR and its proved facts. The facts can travel in the crate's theorem file, which holds the MIR with its proofs already.
- With facts missing, or for other MIR, the optimizer makes the code that it makes today, still proved.
- An unproved build never gets facts, since there a fact would be only a claim.
- `--profile` is an optional input already, but it is only advice. Facts are relied on, so the optimizer's theorem has to name them as a premise, and the verdict has to discharge it.

## Earlier work (two rounds of web search on 2026-12-24, not a full survey. Not reviewed by astra-rattle)

Read from abstracts and search summaries, except where noted. Read the papers themselves before we cite or build on them. Don't claim to be first.

- **Menon et al., "A Verifiable SSA Program Representation for Aggressive Compiler Optimization", POPL 2006.** The closest. Safety facts are proof variables inside the compiler's representation, and they survive aggressive optimization. Prototype in the StarJIT compiler. Compare its way of keeping facts attached with our requirement to trace them both ways.
- **Xi and Pfenning, "Eliminating Array Bound Checking Through Dependent Types", PLDI 1998.** Types carry the proof that an index is in range, so the check goes.
- **Ebrahimzadeh and Shaikhha, "Super-Analysis for Aggressive yet Scalable Compiler Optimization", arXiv 2611.17737, November 2026** (partly read). The compiler finds the facts itself with an SMT solver. No contracts, no checked certificates and no verified compiler, as far as we read. Gains vary: 3.78x on one Julia kernel, about 1.1x on SHA-256, and some programs got slower. So measure first.
- **CompCert:** a verified C compiler, whose theorem carries properties proved of the source over to the machine code.
- **HACL\*, Fiat Cryptography, s2n-bignum:** proved cryptographic code in wide use, in places faster than what it replaced.

Not found: one system with proofs from the source's contracts, an optimizer that relies on them, and a theorem down to the machine code. Still to look at: SPARK/Ada, Jasmin, CakeML, ATS, F\*/Low\*.
