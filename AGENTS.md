# Working with this repository

Rattle is a Rust-like language whose contracts and proofs are written in AnTT, a proof assistant. Neither is Rust, Lean or Agda, so read the matching skill before you write any.

| To write | Read |
|---|---|
| Rattle code, contracts or proofs (`.rt` files, `specs/`, `proofs/`) | [skills/rattle/SKILL.md](skills/rattle/SKILL.md), then the one below |
| AnTT definitions or proofs (`.antt` files) | [skills/antt/SKILL.md](skills/antt/SKILL.md) |

The compiler has to be [built from source](rattle/README.md#building-from-source) first, which takes hours. Check for `rattle/build/rattle` before you start that.

## Keep the progress site current

`site/` is published as this fork's [Show & Tell page](https://pmarreck.github.io/rattle/) by GitHub Pages on [matching pushes](.github/workflows/pages.yml) to `main`. Every pushed batch of work adds an entry to the newest day in `site/src/DevlogData.elm`, or starts a new day. Say what a visitor can now see or trust, what was found to be wrong, and what is still missing. Correct older entries that turned out to be false. Cost limits are "checked" and not "proved" until [the counting is proved](docs/plan_context/cost/proving_the_count.md).


## Public claims

This covers the README, the documents, the progress site and commit messages.

- Say that something is proved only if a proof covers it as stated. Otherwise say plainly that it was tested or checked, on which inputs, and what is trusted.
- Before a push, an agent that didn't write the text checks each new or changed claim against the code and the evidence. Name the reviewer in the commit message. Without that review, don't publish the claim.
- When a published claim turns out to be false, correct it at once and on its own. Don't make the correction wait for the fix.
