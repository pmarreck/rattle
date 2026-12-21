# General MIR rule preservation, whole-program determinism and static DAG stack bounds

Library `Rules` under `lab/determinism/rules` lifts the earlier single-program
proofs (`Witness.shared`) to **arbitrary** admitted call DAGs (`Closure.Admitted`)
over the upstream `RattleDenotation` semantics, and establishes a compile-time
static call-DAG stack bound theorem that eliminates per-call runtime stack
guards.

## Proof structure

| Module | Declarations | What is proved |
| --- | --- | --- |
| `Rules.Expr` | 16 | Pure scalar/operand/rvalue evaluation (`expr_pure`, `run_rvalue_pure`), strict expression admissibility (`allowed_strict`), target-independent scalar layout (`scalar_layout_target`, `scalar_has_type_target`), and context-independent read/expression agreement (`read_agrees`, `read_as_agrees`, `expr_agrees`) |
| `Rules.Stmt` | 17 | No late method dispatch (`no_late_method`), no table building (`no_builds_tables` requiring `generics.parameter_count = 0` and `generics.terms = []`), non-indexed inductive `CallTree` and its lowering `to_tree`, and structural soundness for statements, bodies and functions (`stmt_sound`, `body_sound`, `fn_sound`) |
| `Rules.Dag` | 21 | Static call-DAG peak stack bound (`stmt_stack`, `body_stack`, `dag_stack`), metered execution `run_ct`, dynamic peak-stack preservation (`stmt_peak_le`, `body_peak_le`, `fn_peak_le`), whole-DAG interpreter (`eval_node`, `eval_node_peak`, `eval_admitted`), and `static_bound_eliminates_guards` proving that any initial stack quota `Q ≥ dag_stack cost root` executes every transitive call with zero stack-overflow traps (plus `refl` instantiations on `Witness.shared`: `320` bytes amd64, `32` bytes ARM64, depth `3`) |
| `Rules.Agree` | 19 | Relational bisimulation `SimCT` over arbitrary call trees (`stmt_ct_agrees`, `body_ct_agrees`, `fn_ct_agrees`), lifted across whole call DAGs (`eval_node_agrees`) to `dag_deterministic`: two executions of any `Closure.Admitted` program under arbitrary target/environment contexts produce identical normal returns |
| `Rules.Lib` | 0 | Re-export module |

Total: **5 modules, 73 declarations admitted, 0 rejected, 0 warnings, 0 holes**
(1.99 s in Nix sandbox `checks.x86_64-linux.rules`).

## Negative controls (10/10 rejected)

`lab/determinism/rules/check` mutates one premise or definition at a time and
verifies AnTT rejects the intended theorem without parse/layout/scope errors:

1. `allowed_strict`
2. `scalar_layout_target`
3. `no_builds_tables`
4. `body_sound`
5. `stmt_peak_le`
6. `body_peak_le`
7. `eval_node_peak`
8. `shared_amd64_bound`
9. `shared_arm64_bound`
10. `scalar_concrete_target`

## Admission soundness fix (`restrict.rt`)

While proving `no_builds_tables`, we caught a soundness gap between upstream
`Tables.builds_tables` (`0 < parameter_count + length terms`) and
`Admission.FunctionOK` / `lab/determinism/mir/restrict.rt`, which previously
checked only `parameter_count == 0`. Both `lab/determinism/mir/restrict.rt`
and `lab/backend/arm64/emit.rt` now also reject `function.generics.terms.len() != 0`
(checked after statement inspection so existing refusal diagnostics for
`indirect.rt` and `generic.rt` remain exact).

## Trust boundary and next steps

- `Rules` proves general determinism and compile-time call-DAG stack bounds
  over the formal `RattleDenotation` semantics for arbitrary acyclic scalar
  MIR programs without loops or storage.
- Runtime certificate verification (`arm64-emit cert` output checked directly
  against serialized MIR bytes inside AnTT) and the matching x86-64
  zero-per-call-guard backend (`X64Codegen` + cross-architecture equivalence)
  are the immediate next milestones.
