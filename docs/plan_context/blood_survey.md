# Three ideas from Blood

[Blood](https://github.com/anomalyco/blood) is an MIT-licensed systems language in early pre-alpha. We read its documents and parts of its source at `e53b5cd` on 2026-12-26. We didn't build or run it, so nothing here says how well these features work.

Its `requires` and `ensures` are checked while the program runs. Its [security page](https://github.com/anomalyco/blood/blob/e53b5cd/.github/SECURITY.md) says that they are not proofs and that its ownership checker still accepts some unsafe programs. So we'd take ideas from it, not guarantees. If we copy code, we keep its license notice and credit it.

## Visible effects

A Blood function lists the services that it uses, such as `needs { std.sys.Clock }`. A test can `provide` a replacement, for example a clock that always shows the same time. Its [guide to effects](https://github.com/anomalyco/blood/blob/e53b5cd/docs/guide/effects.md) has an example.

For Rattle, the list would have to be proved and not only checked by the compiler: a function that doesn't list the clock never reads it, and neither does anything that it calls. An unknown or foreign call counts as having every effect.

## Leaving out lifetimes

Blood has no lifetime parameters. Its compiler infers what a returned borrow may refer to, and an author can also state it in the signature. The [ownership rules](https://github.com/anomalyco/blood/blob/e53b5cd/docs/features/ownership-spec.md) explain this with examples. Because callers depend on what was inferred, a change inside a function can become an error somewhere else.

Our idea differs. Rattle has explicit lifetimes, and the compiler would infer missing ones, show them and offer to write them into the source. A written signature keeps what callers have to know about lifetimes stable. It doesn't protect them from every change of a body, since a cost limit for example is also checked against bodies. The compiler must never change a public type silently.

A wrong guess wouldn't have to be trusted. The borrow checker isn't part of what Rattle trusts, because [AnTT checks its output](../../rattle/docs/THREAT_MODEL.md#what-is-trusted).

## Small counterexamples

Blood's property tests try to shrink a failing input and support replaying it. Depending on the tool, that means a command to run or a token to pass back into the API, and the token can be missing. Its [verify library](https://github.com/anomalyco/blood/blob/e53b5cd/pkg/verify/README.md) describes the details.

When a proof in Rattle fails, we could run the function on generated inputs that meet its `requires`, look for one that breaks the promise and try to make it smaller. Finding none proves nothing, and the message has to say so.
