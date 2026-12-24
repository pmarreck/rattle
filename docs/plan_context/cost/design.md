# Verified Resource & Complexity Contracts for Rattle (`Cost` Monoid & `#![bounded]`)

> **Note, 2026-12-24:** this is the design as approved on 2026-12-21. Not yet true: no backend refines `space` to a real stack, the MIR counts are checked and not proved (`bounded.rt` does the counting and is trusted), `retained` does not exist, and no guard is removed on the strength of a `cost` clause.

## Motivation

Upstream Rattle's [THREAT_MODEL_DETAILS.md](../../../rattle/docs/THREAT_MODEL_DETAILS.md#L27)
explicitly notes that even `#[total]` proves neither stack, heap, nor step bounds:
a function that runs in $O(n^2)$ or triggers OOM still satisfies functional
`ensures` and receives a clean verdict. In agentic development, this leaves
algorithmic blowups and hidden allocations invisible to functional contracts and
dependent on noisy post-hoc empirical benchmarks.

## Architectural Decisions (Owner-Approved 2026-12-21)

### 1. Concrete parametric upper bounds (implying Big-$O$)
- Functions declare **concrete parametric upper bounds** over input sizes (e.g.
  `steps(n) ≤ 12 * n + 40`, `mem_bytes(n) ≤ 2 * n`, `peak_mem(n) ≤ 256`), rather
  than bare asymptotic $O(\cdot)$:
  - Prevents constant-factor gaming (`10^9 * n + 10^12`).
  - Composes cleanly across calls by algebraic substitution.
  - Directly implies asymptotic complexity classes (`≤ O(f(n))`) and gives exact
    compile-time budgets that erase runtime stack/OOM/gas guards.

### 2. Architecture-independent memory contract (`space` / `retained`)
- Language-level complexity contracts do **not** hardcode von Neumann `stack`
  vs. `heap`:
  - `peak_mem(inputs)` (`space`): peak live transient scratch bytes required
    during the call (excluding caller-owned input/output buffers).
  - `retained(inputs)` (when returning owned allocations): net newly owned bytes
    outliving the call (`0` for in-place / streaming kernels).
- Each target backend (`X64Codegen`, `Arm64Codegen`, Apple SME2, or future
  scratchpad/accelerator targets) proves a **refinement bound** mapping its
  physical backing pools (`stack + heap`, `stack + 64B d8-d15 + ZA tile`, SRAM,
  etc.) into `peak_mem`.

### 3. Structured `Cost` monoid (compute + data movement + live footprint)
```antt
pub record Cost : Type 0 where
  pub steps     : ℕ   -- MIR steps (and retired machine instructions at backend layer)
  pub mem_bytes : ℕ   -- total bytes read + written (bandwidth / memory-wall proxy)
  pub peak_mem  : ℕ   -- peak live transient space (bytes)
```
- **Compute (`steps`)**: proved at **both** layers:
  1. Target-independent MIR steps (`Rules.Cost`) catching algorithmic regressions.
  2. Exact retired machine instructions (`step_x64` / `step_a64` counts in
     `X64Codegen` / `Arm64Codegen`), directly verifiable against hardware
     `perf instructions:u`.
- **Bandwidth (`mem_bytes`)**: metering total linear byte-buffer read/write
  traffic (`ldrb`/`strb` on AArch64, `movzbq`/`movb` on x86-64; excluding local
  frame spills, which live in `peak_mem`) from Day 1 catches multi-pass rescans
  / cache thrashing and avoids a rewrite tax when extending the monoid later
  with cache-line ($B = 64\text{B}$ amd64 / $128\text{B}$ M4 Max) external-
  memory I/O complexity $Q(n; M, B)$ or syscall I/O budgets.

### 4. Two-phase rollout (avoiding both premature parser churn and losing the frontend goal)
- **Phase 1 (Inside `01a29ab473907a90bc544b2eea0dad51` & `01a29ab473c77065af4e9034916b45aa`)**:
  - Implement and prove the `Cost { steps, mem_bytes, peak_mem }` monoid across
    `Rules`, `X64Codegen`, and `Arm64Codegen` on real bounded loops, live
    mutable byte storage (WASM-style linear views + proven offsetting), and
    compiler-emitted SIMD/SME2 loops.
  - Validate how `Cost` interacts with loop measures, SIMD lane widths, and
    runtime vector lengths (`cntb`) with 3-second AnTT edit cycles.
- **Phase 2 (Tracked first-class milestone in `PLAN.md` immediately following Phase 1)**:
  - Integrate first-class **crate-level opt-in `#![bounded]`** (mirroring
    Rattle's `#![total]` / `#![never_panics]` compatibility model so unannotated
    Rattle code keeps compiling) and **function-level `cost { ... }` clauses**
    directly into the Rattle compiler frontend (`rattle/compiler/syntax`,
    `resolve`, `typeck`, `elaborate`, `proving`, `mir`, `encoding`, and verdict).
  - Unannotated external calls from `#![bounded]` crates are rejected unless
    supplied with an explicit declared bound/axiom, closing the upstream threat-
    model gap natively in the language.
