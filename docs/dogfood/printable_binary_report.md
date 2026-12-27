# Fresh-LLM Dogfooding Report: PrintableBinary in Rattle (including `#![bounded]` & `cost` contracts)

**Date:** 2026-12-22  
**Compiler:** `rattle/build/rattle` (Phase 2 `#![bounded]` + `cost { steps, mem_bytes, space }` build on `x86_64-linux`)  
**Specification:** [docs/specs/printable_binary.md](../specs/printable_binary.md) (cleanroom spec; `../printable_binary` was not inspected)

> **Spec correction caught during dogfooding:** Section 4's last test vector initially had `0xFF -> C5 BC (ż)` instead of `0xFE -> C5 BC (ż), 0xFF -> C5 BB (Ż)` from Section 6's canonical table. Fixed in `docs/specs/printable_binary.md`.

---

## 1. What Was Built, Verified, and Measured

Stages 1, 2 and 3B passed `theorem` under `#![targets("x86_64-linux")]`, `#![total]`, and `#![bounded]`, with zero axioms, linking against `core`. Stage 3A timed out. The native runs used `build --unproved`. Only Stage 3B was kept, so the earlier stages can't be replayed from this repository.

| Stage | Scope | `contracts` | `theorem` | `build` + native run | Result / Notes |
| --- | --- | ---: | ---: | ---: | --- |
| **Stage 1 (`pb1`)** | 76-byte subset (66 identity ASCII + 10 non-passthrough bytes); `encode_byte`, `decode_glyph_raw`, `roundtrip_check`, `decode_glyph`, `encode_slice`, `decode_slice`, `main` | `8.09s` (exit `0`) | `27.12s` (exit `0`) | `0.14s` (exit `0`, run `0`) | **PASS** — 100% `default_tactic = auto` + `Invariants.antt`, zero custom proofs. |
| **Stage 1 (negative control)** | Mutated 1 byte in `encode_byte` (`0x00`: `0xB7 -> 0xB8`) | reused | `18s` (exit `1`) | — | **REFUSED** on `encode_byte` `goal returns-clause-spec`. |
| **Stage 2 (`pb2`)** | Full 256-byte canonical table (flat 190-arm `match`), bounds-only contracts (`1 ≤ len ≤ 3`, slice bounds), full 256-byte runtime round-trip + invalid/truncated UTF-8 checks | `6.46s` (exit `0`) | `20.16s` (exit `0`) | `0.26s` (exit `0`, run `0`) | **PASS** after raising `decode_glyph_raw` `cost space` from `256` to `1024` (MIR summed locals across 190 `return`s to `803` bytes). |
| **Stage 3A (`pb3`)** | Full 256-byte flat `match` + full 256-byte AnTT functional specs + reflection bijection proof (`all_rt_ok 256 ≡ true`) | `6.82s` (exit `0`) | `>120s` timeout | — | **Scaling cliff:** `proofs/Lib.antt` + `roundtrip_byte` checked in `26.39s`; flat 190-arm `encode_byte` left 1 open goal at `37.13s`; flat 190-return `decode_glyph_raw` timed out at `60s`. |
| **Stage 3B (`pb3b`)** | **Full 256-byte PrintableBinary modularized into 52 `#[bounded]` functions** (`enc_hi_0..15`, `dec2_*`, `dec3_*`, each ≤16 arms) + full functional specs + **full 256-byte `roundtrip_byte` (zero preconditions)** + **65,536-pair `encode_byte_injective`** + `decode_glyph`, `encode_slice`, `decode_slice`, `main` | `80.54s` (exit `0`) | `122.61s` (exit `0`, 3.37 GB RSS) | `1.19s` (exit `0`, run `0`) | **PASS (100% verified)** — 52 bounded leaf/dispatch functions + full 256-byte bijection & injectivity + panic-free terminating slice loops + native run exit `0`. |

### Proven Properties in Stage 3B (Permanently Preserved at `lab/codec/printable_binary/`)

> **Reproducibility & Proof Scope (updated 2026-12-23):** The complete Stage 3B (`pb3b`) crate source, specifications, proofs, and replay + negative-control script are permanently committed under [`lab/codec/printable_binary/`](../../lab/codec/printable_binary/README.md) (`bash lab/codec/printable_binary/check.sh`). Note carefully the boundary between what is formally proved in AnTT and what remains open: `roundtrip_256` and `encode_byte_injective` prove single-byte round-trip and single-byte injectivity across all 65,536 ordered pairs of single bytes (`b1, b2 < 256`), whereas **arbitrary-length slice composition** (`∀ slice, decode_slice(encode_slice(slice)) == Ok(slice)`) and formal invalid/truncated UTF-8 rejection theorems on `decode_slice` remain open follow-ups (separate from the exhaustive 65,536 two-byte sequence check in `lab/codec/check.lua`).

> **Note, 2026-12-24:** cost limits are checked, not proved, since the compiler's counting is trusted. On that date the crate had 55 functions with cost limits, including the slice functions. See the [current coverage](../../lab/codec/printable_binary/README.md). Later commits addressed Bugs #1 and #2 and Friction #3 to #5 below.

1. **52 `#[bounded]` functions** (`is_passthrough`, `enc_hi_0..15`, `encode_byte`, `dec2_*`, `dec2`, `dec3_*`, `dec3`, `decode_glyph_raw`, `roundtrip_byte`) verified for `cost steps`, `cost mem_bytes { 0 }`, and `cost space`.
2. **Exact functional equivalence** to Section 6's 256-byte table (`specs.encode_byte` and `specs.decode_raw`) plus length bounds (`1 ≤ len ≤ 3`).
3. **Full 256-byte single-byte round-trip (`roundtrip_byte(b: u8) -> bool`, zero `requires`, `ensures { result ≡ true }`)** proved via computational reflection in AnTT (`all_rt_ok 256 ≡ true` by `refl` + 5-line structural induction `all_rt_sound`).
4. **Full 256-byte single-byte injectivity (`encode_byte_injective`)**: `(b1 b2 : ℕ) → b1 < 256 → b2 < 256 → encode_byte b1 ≡ encode_byte b2 → b1 ≡ b2`, proved in 3 lines of path algebra from `roundtrip_256` (distinct from arbitrary-slice round-trip).
5. **Safe, terminating slice loops (`decode_glyph`, `encode_slice`, `decode_slice`, `main`)**: `#![total]` panic-free, zero OOB indexing, verified termination measures, and buffer-length bounds (`3 * length input.now ≤ length out.old` -> `result ≤ 3 * length input.now`).

---

## 2. Pros / What Worked Smoothly

1. **`default_tactic = auto` + `Invariants.antt`** verified Stage 1 (76-byte subset + both slice loops + `main`) on the first try with zero custom proof terms. Struct field access (`result.b0`, `result.len`) worked directly without `impl Model`.
2. **Computational reflection in AnTT** proved all 256 round-trips by `refl` with zero solver overhead, and 65,536-pair injectivity took 3 lines.
3. **AnTT's `rw` diagnostics** immediately told us when a rewrite direction was inverted (`"The path's other endpoint does occur in the goal: eq in the list, without the ←, rewrites that one."`).
4. **Missing `cost` clause and loop-in-bounded diagnostics** were clear and honest.
5. **`rattle build --unproved`** took `0.14s–1.19s`, making test-vector iteration fast before proving.

---

## 3. Bugs & UX Friction Points Found (with Verbatim Errors)

### Bug #1 (High): `--only PREFIX` fails on multi-function `#![bounded]` crates
Running `theorem --trial --only enc_hi_0 --no-callees` on the passing Stage 3B crate failed with **145 errors** for every unselected function:
```text
error: `Rattle.pb3b.crate.contracts` doesn't export `enc_hi_8-cost-mem_bytes`
```
**Root cause:** `bounded::check_crate` emits cost obligations for all bounded functions in `whole` even when `--only` filtered `crate.contracts` to unselected functions.

### Bug #2 (High): `#[bounded]` rejects concrete tuples `(u8, u8)` and fixed-size arrays `[u8; 4]` / `const` arrays
Concrete `(u8, u8)`, `[u8; 4]`, and `const TABLE: [u8; 4]` lookups all failed with:
```text
error: bounded function `probe::ret_array`: cannot determine static byte size of generic or unsized type
```
Neither type is generic or unsized, and the error never names the offending type or MIR local.

### Friction #3: Violated `cost` bounds print opaque `grind_qf` tactic failures
```text
error: change the statement, or bring in a hypothesis that makes it hold — `grind_qf`: the goal does not follow.
      The hypotheses hold, and the goal fails, where it asks for `Prim.Native.Nat.◌≤◌ 36 (Rattle.failc2.crate.contracts.is_passthrough-cost-steps these-ghosts this-call b)`
```
Never mentions a `cost` bound failed, points at `fn` instead of the `cost` clause, prints opaque internal symbol names instead of the declared bound (`2`), and uses prefix mixfix `Prim.Native.Nat.◌≤◌`.

### Friction #4: `cost space` sums mutually exclusive `match` branches
190 mutually exclusive `return Decoded { ... }` arms summed MIR locals across all branches (`803` bytes) instead of taking the branch-wise maximum.

### Friction #5: `core` library lacks O(1) `cost` annotations
Calling `input.len()` inside a `#[bounded]` function fails with:
```text
error: bounded function `pb1::decode_glyph` calls unbounded function `core::slice::impl-RefSlice-a-T-3::len`, which has no `cost` clause
```
And leaks the internal mangled impl path `impl-RefSlice-a-T-3::len`.

### Friction #6: Proof scaling cliff on flat 190-arm `match`
A flat 190-arm `match` creates a 190-deep right-nested `inr` sum in AnTT; splitting into ≤16-arm helpers made the entire 256-byte crate verify cleanly in ~2 min.

### Friction #7: Standalone CLI ergonomics outside Bazel
Running `rattle contracts` / `rattle theorem` outside Bazel requires ~42 `--logic NAME=FOLDER` flags.

---

## 4. Actionable Follow-Ups (Tracked Directly into Compiler Fixes)

1. **Immediate (this compiler pass):**
   - Fix **Bug #1** (`--only` filtering in `bounded::check_crate`).
   - Fix **Bug #2** (support `MirTerm::Array` and concrete instantiated `MirTerm::Named` tuples/aggregates in `ty_layout_depth`, plus name the offending type on failure).
   - Fix **Friction #3** (ensure `bounded::explain` intercepts BOTH `<fn>-cost-<dim>-ok` AND `grind_qf` refusals mentioning `.<fn>-cost-<dim>` / `.<fn>-cost` at `info.location`, formatting declared vs computed MIR cost + per-callee breakdown + AnTT counterexample!).
2. **Next milestone (`01a29f64559b7403af9f5bf13f39a1eb`):**
   - Lift certified counting loops (`while i < n`, `while i < data.len()`) and O(1) `core::slice::len` cost annotations into `bounded.rt` so `encode_slice`, `decode_slice`, and `zlib` loops can be checked natively under `#![bounded]`.
3. **Docs:** Document the "≤16-arm `match` + computational reflection" proof pattern in `skills/rattle/SKILL.md`.
