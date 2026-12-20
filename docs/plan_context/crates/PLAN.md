# PLAN

Work estimates cover engineering. Each extension also needs renewed [soundness evidence](../soundness.md).

## Larger crates
- Revisit after measuring false rejections on the restricted corpus. Resolve generic calls, traits and drops. (ETC: 16, impact: 10, exposure: 5, upfront: 7, carrying: 4, id: 01a28fad74037793beceeb5ecc93c431)
- Prove or reject local mutation and aliases. Test with the byte codec. (ETC: 16, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad745a7786995112400c8c5e35)
- Version effect summaries, invalidate them on dependency changes and recheck specialization. (ETC: 16, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad74957ca9b5c30e40b16e054a)
- Check diagnostics and negative fixtures across libraries. (ETC: 12, impact: 5, exposure: 5, upfront: 6, carrying: 3, id: 01a28fad74db7a4eb98884c955c55f5a)

## Possible next experiment

- Try one concrete generic identity and counterexamples before estimating trait resolution. See [sub-estimates](../mir/results.md#possible-next-experiment). (ETC: 2, impact: 5, exposure: 5, upfront: 3, carrying: 2, id: 01a291a28cfb7bd5b94a59364f8028aa)
