# Restore the native determinism investigation

Read [SYNTHESIS](SYNTHESIS.md) first. It contains the complete argument. This is research at `21420167a018952b0174808b44517273c9c25876` on 2026-12-21 EST. No new implementation, acceptance policy or proof is implied. Check `git rev-parse HEAD`, `git status --short` and diff the relevant paths against that pin. Recheck symbols, serialized inputs, toolchain, ABI and actual installed bytes before reusing any claim. Read repository AGENTS.md and matching skills before writing Rattle or AnTT. Preserve upstream paths and existing controls.

**Question.** Can randomized amd64 Linux and arm64 Linux/macOS executions produce one ordered observation for every admitted input and logical budget? Candidate answer uses opaque object identity, checked offsets and private machine state. Prove every implementation refines one inhabited metered semantics, including exact failures, prefixes and fair divergence. Containment permits wrong objects. Exposed pointer bytes leak placement. The existing backend permits immediate overflow. ARM routines are handwritten. Apple reserves x18.

**New evidence.** `storage.rt` still fails the ordinary restriction. A separate unproved amd64 build of the same captured MIR produced a 93-byte baseline main with stores 2→3 and reload, versus six optimized bytes returning 3 without a local guard. Neither ELF was run.

**Implementation update after the paper.** Read [the live-byte result](storage.md) before repeating work. It covers the independently decoded application, linked starts with explicit premises, a pre-free witness, every legal placement, the changed store and both refusal sites. The filter still refuses it. [Isolated amd64 probes](probes.md) reproduced different physical cutoffs for the two compilations. Next prove baseline memory and optimized erasure separately, retaining logical charges. Add a caller-visible output buffer.

Open only what the next task needs.

| Need | Read |
|---|---|
| Concrete files, tests, milestones and estimates | [IMPLEMENTATION](IMPLEMENTATION.md) |
| Statements, dependency order, hypotheses and countermodels | [OBLIGATIONS](OBLIGATIONS.md) |
| Tradeoffs and reasons to change direction | [DECISIONS](DECISIONS.md) |
| Primary references, scope and repository declarations | [SOURCES](SOURCES.md) |
