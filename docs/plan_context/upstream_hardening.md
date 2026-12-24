# Upstream Rattle & AnTT Soundness, Security & Parser Hardening

When our fork transitions from Phase 1 (zero upstream edits under `antt/`,
`rattle/`, `x86-model/`) into Phase 2 (compiler frontend modifications for
`#![bounded]` and `cost { ... }`), we should harden the inherited upstream
`r1-3237c1` codebase against every publicly disclosed parser, type-checker,
and proof-assistant bug before relying on it for new frontend features:

## 1. Verified-Parser Bugs (modulovalue, 2026)

Source: <https://modulovalue.com/blog/bugs-in-a-verified-parser/>

1. **Duplicate/shadowed import or macro/syntax edge-case acceptance** (parser
   spec vs implementation mismatch allowing malformed/ambiguous constructs
   through the verified parser boundary).
2. **Lexer/UTF-8/tokenization boundary bug** (also tracked upstream/forks such
   as `openrattleorg/rattle#1061`).
3. **AST / span / precedence discrepancy** between the AnTT grammar model and
   the Rust/Rattle parser driver.

Every fix must land with an exact MFIC regression test proving the bug fails
on unmodified `3237c1496bb7` and is rejected cleanly after the patch.

## 2. Public Fork Bug Fixes & Soundness Audit

Surveyed active public forks as of 2026-12-21:

- **`openrattleorg/rattle`**: verify applicability of `#1061` (modulovalue bug
  #2), `#1140`, `#1250`, and `#1261` against our `3237c1496bb7` snapshot.
- **`New1Direction/rattle`**: audit AnTT kernel soundness patches (`C93-a`,
  `C93-b`, `C116`) and consider a spec-vacuity gate (like `rattle-gate`) to
  ensure `requires`/`ensures` contracts cannot be satisfied vacuously.
- **No duplication with our core roadmap** (survey of 2026-12-21, not verified again. Our own equivalence proofs are about models, and not about the emitters): neither `openrattleorg/rattle`,
  `xymoxy/rattle` (unproved ARM64), `New1Direction/rattle`, nor
  `davesnx/rattle` (Wasm32) provides proved cross-architecture x86-64 ↔ ARM64
  machine equivalence, zero-guard bounds/stack elimination, `Cost`/`#![bounded]`
  complexity contracts, or Apple SME2 support.

## 3. Sequencing

> **Note, 2026-12-24:** Phase 2 has begun, and `antt/` and `rattle/` now differ from upstream.

Tracked right ahead of Phase 2 (`#![bounded]` + `cost { ... }` frontend) so
Phase 1 preserves byte-for-byte upstream cleanliness (`3237c1496bb7`) while
ensuring Phase 2 builds on a patched, sound compiler and AnTT kernel.
