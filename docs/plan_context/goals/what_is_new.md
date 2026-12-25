# What is ours, what is earlier work, and what may be new

Owner, 2026-12-24: "Obviously be honest about what we've accomplished, what has prior art, and where we have perhaps exceeded previously known capabilities."

- **Upstream's (Anthropic):** the language, AnTT, the compiler with its optimizer, and the proof from MIR to x86-64 bytes. Any text about our results has to say so.
- **Ours:** `#![bounded]` (checked, not proved) and the work on the cost count. Also ours, but not published yet: the mark for finite streams with its theorem, and `printable-binary` with its proof.
- **Earlier work by others:** see "Earlier work" in [the optimizer's facts](../compiler/facts_for_the_optimizer.md) and [the stack design](../stack/never_overflows.md).
- **May be new, not shown:** a real program with input and output, proved not to run forever under stated conditions, in the same verdict as its contract and its machine code. That work isn't published yet. One search for that found nothing on the subject, which is no evidence either way.
- Before we post: a proper survey, by reading the papers, reviewed by the other agent. Until then no text says "first" or "new".
