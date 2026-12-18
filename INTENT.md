# Rattle research fork

This fork asks when a developer can predict the result of a program across
all allowed executions, and how much of that claim a checker can establish.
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

Success means a reproducible experiment on x86-64 Linux with explicit
assumptions, negative controls and a record of which checks actually ran.
The [threat model](rattle/docs/THREAT_MODEL.md) applies. Neither a compiler
fixed point nor a passing example establishes soundness. This work has no
production or upstream deployment target.
