# General MIR rule preservation, whole-program determinism and static DAG stack bounds

> **Note, 2026-12-24:** the backends rely on the same idea when they omit stack guards, but their frame sizes are not connected to this theorem. Counts are as of this milestone.

Library `Rules` under `lab/determinism/rules` lifts the earlier single-program
proofs (`Witness.shared`) to **arbitrary** admitted call DAGs (`Closure.Admitted`)
over the upstream `RattleDenotation` semantics, proves that the model evaluator's
peak stays under a static call-DAG sum of supplied per-function frame costs, and defines the shared 64-bit backend admission & machine-result
interface (`Rules.Machine`).

## Proof structure

| Module | Declarations | What is proved |
| --- | --- | --- |
| `Rules.Expr` | 16 | Pure scalar/operand/rvalue evaluation (`expr_pure`, `run_rvalue_pure`), strict expression admissibility (`allowed_strict`), `pointer_size`-only scalar layout (`scalar_layout_target`, `scalar_has_type_target`), and context-independent read/expression agreement (`read_agrees`, `read_as_agrees`, `expr_agrees`) |
| `Rules.Stmt` | 17 | No late method dispatch (`no_late_method`), no table building (`no_builds_tables`, discharging `generics.parameter_count = 0` and `generics.terms = []` directly from `FunctionOK`), non-indexed inductive `CallTree` and its lowering `to_tree`, and per-function structural soundness (`stmt_sound`, `body_sound`, `fn_sound`) |
| `Rules.Dag` | 21 | Static call-DAG peak stack bound (`stmt_stack`, `body_stack`, `dag_stack`), metered execution `run_ct`, dynamic peak-stack preservation (`stmt_peak_le`, `body_peak_le`, `fn_peak_le`), whole-DAG interpreter (`eval_node`, `eval_node_peak`, `eval_admitted`), and `static_bound_eliminates_guards` (plus `refl` instantiations on `Witness.shared`) |
| `Rules.Agree` | 21 | Relational bisimulation `SimCT` over arbitrary call trees (`stmt_ct_agrees`, `body_ct_agrees`, `fn_ct_agrees`), lifted across whole call DAGs (`eval_node_agrees`) to `dag_deterministic` under **only `c1.declarations.target.pointer_size ≡ c2.declarations.target.pointer_size`** — explicitly instantiated on `x86_64` (`page_size = 4096`) vs `apple_m4_target` (`page_size = 16384`, `has_fetch = true`) |
| `Rules.Machine` | 13 | Shared cross-architecture backend interface: `ExecResult` (`exec_ok` / `exec_trap` / `exec_fault`), `scalar64`, `encode_val`, `Slot64`, `Arg64`, `Args64`, `Expr64`, `Stmt64`, `Body64`, `Params64`, `Fn64`, and `BackendAdmitted` (enforcing `scalar64`, `≤ 8` params/args, `< 2^64` constants, and well-scoped `Exit` depths) |
| `Rules.Cost` | 26 | Architecture-independent `Cost { steps, mem_bytes, peak_mem }` monoid with proved monoid laws (`cost_seq_zero_left`, `cost_seq_zero_right`, `cost_seq_assoc`), `cost_repeat` space/step bounds (`cost_repeat_zero_space`, `cost_repeat_step`), `CostLe` preorder, and `MachineCostMap` / `scale_cost_mono` scaling law |
| `Rules.MemLoop` | 40 | Target-independent linear byte-storage (`ByteMem`, `SameBuf`, `OutsidePreserved`) & statically bounded loop kernel (`MemExpr`, `MemStmt`, `IdxInBounds`, `ExprSafe`, `StmtSafe`), checked vs unchecked evaluators (`eval_expr`, `eval_for`, `eval_stmt`), static `Cost` metering (`static_stmt_cost`), compile-time bounds-check elimination & cross-base determinism (`eval_stmt_sound`), concrete `fill_and_xor_stmt` (`fill_and_xor_cost_exact`), and `oob_store_traps` negative witness |
| `Rules.Lib` | 0 | Re-export module |

Total: **8 modules, 155 declarations admitted, 0 rejected, 0 warnings, 0 holes**,
with **16/16 semantic negative controls** rejected (`allowed_strict`,
`scalar_has_type_target`, `no_builds_tables`, `body_sound`, `stmt_peak_le`,
`body_peak_le`, `eval_node_peak`, `shared_amd64_bound`, `shared_arm64_bound`,
`scalar_concrete_target`, `cost_repeat_zero_space`, `cost_repeat_step`,
`idx_in_bounds_lt`, `eval_stmt_sound`, `fill_and_xor_cost_exact`,
`oob_store_traps`).

## Admission soundness fix (`Admission.FunctionOK` & `restrict.rt`)

`Deterministic.Admission.FunctionOK` directly includes `f.generics.terms ≡ []`
(alongside `parameter_count ≡ 0`), so `no_builds_tables` requires no external
premise. Both `lab/determinism/mir/restrict.rt` and the fork backends
(`lab/backend/arm64/dag.rt`, `lab/backend/x86_64/dag.rt`) enforce this check.

## Honest trust boundary

- `Rules.Stmt.fn_sound` links each admitted function's `CallTree` to upstream
  `RattleDenotation.run_function`, and `Rules.Agree.dag_deterministic` /
  `Rules.Dag.static_bound_eliminates_guards` operate over the composed
  whole-DAG evaluator `eval_admitted`.
- Linking the composed `eval_admitted` directly to upstream linked whole-program
  execution (and extending admission beyond acyclic scalar call DAGs to live
  mutable byte storage, bounded loops, and SIMD) remains an explicit trust
  boundary and next milestone.
