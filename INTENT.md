# Rattle research fork

This fork aims to prove determinism for every program admitted for
deterministic execution and to support ARM64 on Linux and macOS.
It asks when a developer can predict a program's observable behavior
across all allowed executions and how much a checker can establish.
It preserves the [upstream release](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
and its notices. All experiments belong to the fork.

Start with a small lossless byte codec. Fix the format independently,
compare actual bytes with independent implementations, prove what we can
about inversion and work, and break the implementation on purpose. Include
invalid inputs. Separate agreement on returns from progress, resource
aborts, ordered effects, replay and reproducible builds.

Compare rejecting unknown effects with proving that different choices
produce the same observation. Evaluate a bounded scheduler and the x86
runner separately, using only trusted examples. Preserve the machine
model's full set of allowed behaviors.

The first experiments run on x86-64 Linux. The [proof roadmap](docs/plan_context/soundness.md)
connects the restricted compiler to the formal semantics. The
[ARM work](docs/plan_context/arm-targets.md) starts with standalone AnTT.
Record assumptions, negative controls and which checks ran on each target.
The [threat model](rattle/docs/THREAT_MODEL.md) applies. Neither a compiler
fixed point nor a passing example establishes soundness. This work has no
production or upstream deployment target.
