# A program that can't run out of stack

Owner, 2026-12-24: "We need to be able to prove the stack can't be blown, as that is yet another quintessential Von Neumann failure mode." Design by opus-rattle, second version, after a review by astra-rattle. Nothing here is built or proved. Paths are under `rattle/compiler/backend` unless they start with `rattle/`.

## Where Rattle stands

- The theorem for an executable allows it to abort for lack of stack at any call. `refinement/behavior/src/Budget.antt`: "Nothing bounds the stack or witness tables yet, so an executable may overflow wherever MIR may." An executable that overflows at once meets every contract, also as `#[total]`.
- An overflow is caught: the process dies with `SIGTRAP` and doesn't corrupt memory. So it is a failure of the program, and not undefined behavior.
- `cost space` in `#![bounded]` counts MIR locals. It isn't the size of the machine's frames, so it bounds no real stack.
- Two builds of one program can need very different amounts (`README.md`). So the claim is about one build.
- **A check at the start exists already** (`runtime/src/launch.rt:151–201`): it halves the wanted stack until the kernel grants it, rounds to pages, and compares with the real `rsp`. `runtime/theory/lemmas/Claiming.antt:477` proves `probe_for top size + 4096 + reserve + 16 ≤ rsp`. The 16 bytes are room for one call.
- `printable-binary`: 16,448 bytes by its frames when it encodes (astra-rattle, an earlier build).

## The claim to prove

> Under the stated assumptions on how it is launched: this executable either refuses to start, with no input or output of the program's own, or it never runs out of stack, in any run and on any input. If it was granted at least H bytes, it doesn't refuse.

- The last sentence matters: without it, a program that always refuses meets the claim.
- "Before every system call" would be false. The startup asks `sysinfo` and `getrlimit`, probes by `rt_sigprocmask` and ignores `SIGPIPE`. So the claim lists the calls that the startup may make, and says that the program's own trace is empty (`refinement/threads/src/Proofs/Solo/Beginning.antt:157–170` hides the startup already).
- H is about the room below the real `rsp`, and not about `ulimit -s`: arguments, environment and rounding take some of it.
- A refusal has to differ from a trap, and from any exit code that `main` can return.

## Steps, for Linux on x86-64 with the proved backend

Extend the existing refinement proof. A checker of the finished file is for a backend without that proof, such as ARM64.

1. **What each routine needs.** For each routine of the build: the larger of its own deepest use, and its live depth at each call plus the callee's need. That covers spills, padding, outgoing arguments, touches below `rsp`, wrappers, helpers, static initializers and tail calls. No recursion at first. A call through a pointer counts as a call of each routine that it may reach. A generator that this doesn't cover is refused.
2. **Tie it to the run.** `refinement/function/src/Frames.antt:15–28` tracks calls, `allocate_stack` and scopes, but a frame there has no name or size. Add a relation beside it, with the routine, the stack pointer, the live storage and the demand at each guard. Use the memory and return facts of `Simulation.antt:135–164`, and strengthen `Reaches.aborts` (171–176). Two traps: preallocated storage must not count twice, and a guard can refuse an address before `rsp` moves.
3. **Exclude every way to the overflow exit,** and not just one name of an abort. Some don't come from size, such as `codegen/baseline/refinement/lemmas/Calls/Uncallable.antt:50–57`.
4. **The start:** put max(16, H) for the 16 bytes, prove that the comparison can't wrap round, and prove the branch that refuses.
5. **Keep the old theorem.** The machine of the MIR may always run out of stack, also with plenty (`before_io`, by astra-rattle). So the stronger statement is about the executable, and the old one follows when the sizes are dropped.

`abi/tables/assembly/src/Reserve.antt:19–22` has 4,112 bytes set aside for the kernel's clock code and the tables' scratch. It isn't charged a second time. That the clock code stays within its 4,088 is assumed.

**Not in the first theorem:** threads, foreign calls, signal handlers, programs that start through a C library, and the space for witness tables, which needs a proof of its own.

## Controls

- H − 1 bytes of room: refuses. H: runs to the end on the input that goes deepest.
- A program that always refuses fails the proof.
- A recursive function is refused.
- A need lowered by 16 for one routine is refused.
- A build without the check overflows when it runs with too little.

## Earlier work (web search, 2026-12-24, from abstracts and summaries)

- **Carbonneaux, Hoffmann, Ramananandro and Shao, "End-to-End Verification of Stack-Space Bounds for C Programs", PLDI 2014.** The same goal: bounds proved on the source and carried to the machine code by a compiler based on CompCert, with an automatic analyzer for functions without recursion. Read it before step 1. We can't claim to be first.
- **Gómez-Londoño and others, "Do You Have Space for Dessert?", OOPSLA 2020.** How much memory a CakeML program needs so that it never runs out, proved down to machine code.
- **CerCo (EU project)** for the cost count: labels carry the cost of object code back to the source, close to our labeled runs. Its compiler wasn't fully certified when the project ended.

## Rattle has a tool for the size already (found 2026-12-24)

`rattle/tools/stack-depth` computes the deepest stack of a program from its MIR and its baseline objects, and prints the chain of calls. Every cycle of calls has to be listed with a bound, or it is refused. `compiler/cli/tests/recursion` holds the compiler itself to 4 MiB with it.

Nothing proves its answers, it trusts the listed bounds, and it covers a proved program only when built with `baseline = True`. A dev or O3 build may need more. So for step 1 it gives a number to compare with, and its walk over calls (instances, pointers, `dyn`, drops, threads) is a list of the cases that our relation has to cover.

## Say how deep a function may call itself (owner idea, 2026-12-24)

A function that calls itself would state a limit on its depth, in numbers or in terms of its arguments, and AnTT would prove it. Today a recursive function can prove that it ends, by a measure that gets smaller. That doesn't state a depth, and `tools/stack-depth` takes its limits from a list that nobody proves.

- With the proved frame sizes of step 1, depth × frame gives the stack for the recursion. So this is how recursion enters the theorem, after the first version without any.
- A limit has to be true of every input. Where the depth comes from the input, such as nested code or nested JSON, the function has to refuse deeper input, or keep its own list on the heap instead of calling itself. The declaration makes the compiler ask for one of the two.
- First use: the five recursive functions of the cost checker, whose limits are listed by hand now.
- Controls: a limit that is one too low is refused, and so is a recursion without a limit in a program that promises to stay within its stack.
