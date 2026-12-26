# A program that can't run out of stack

Our goal is to rule out stack overflow in a running program. We have [a proof for a model](../../../lab/stack/README.md). The link between the model and the machine code remains open. Backend paths below are relative to `rattle/compiler/backend`.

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

## Planned controls

- For a program that requires H bytes by contract, test startup with H − 1 and H bytes available. Require refusal in the first case and entry in the second, subject to alignment. A conservative estimate alone cannot tell us which input uses the most space or whether H − 1 would overflow.
- A program that always refuses fails the proof.
- A reachable self-call that adds at least one byte must have no finite certificate in the model. An unreachable one must leave the bound alone.
- In an example with a tight bound, lower the allowance for one routine by one byte and require the relevant inequality to fail.
- A build without the check overflows when it runs with too little.

## Earlier work (web search, 2026-12-24, from abstracts and summaries)

- **Carbonneaux, Hoffmann, Ramananandro and Shao, "End-to-End Verification of Stack-Space Bounds for C Programs", PLDI 2014.** The same goal, reached for C with a compiler based on CompCert. Read on 2026-12-25: see the next section. We can't claim to be first.
- **Gómez-Londoño and others, "Do You Have Space for Dessert?", OOPSLA 2020.** How much memory a CakeML program needs so that it never runs out, proved down to machine code.
- **CerCo (EU project)** for the cost count: labels carry the cost of object code back to the source, close to our labeled runs. Its compiler wasn't fully certified when the project ended.

## What the PLDI 2014 paper does, and what we take from it

Read by opus-rattle on 2026-12-25, sections 3, 5 and part of 6. astra-rattle checked Theorem 1.

- **A run is a list of calls and returns.** A metric gives each function a number of bytes: a call adds it, and a return takes it away. The weight of a run is the supremum of the sums over its finite beginnings, so it covers runs that never end, and it may have no bound. Calls to the outside are events too, which the paper prices at zero.
- **The size stays open until the frames are laid out.** The bound is proved for every metric, and the compiler then supplies the real one: the frame of each function and its return address.
- **Two parts, proved apart.** The compiler's passes don't raise the weight. And a program whose weight fits in sz bytes runs on a machine with a stack of sz + 4 bytes without an overflow, where the 4 are the return address of main's caller. The theorem assumes that the source program doesn't go wrong when its stack has no end. That machine has one block for the whole stack and a real stack pointer.
- **The analyzer needs no recursion.** It walks the call graph from the leaves up, and gives a bound with its proof for each function. It also has no function pointers. Recursive functions get their bounds by hand, in a logic for it.
- **Cost:** about 5,000 lines of Coq on about 90,000 of CompCert. Checked on more than 3,000 lines of C. Frames of variable size, inlining and tail calls are left out.

What this means for the steps above:

1. Use their weight as the definition in step 1: the supremum of the sums over the finite beginnings of a run, with the metric open. A price for each call place is our change to it. It is easier to state than "the deepest use", and it fits our relation beside `Frames.antt`.
2. Rattle proves one step from MIR to machine code, and the optimizer has run before it. So we need no proof for each pass, and inlining does no harm: the bound is about the MIR that the backend gets. Tail calls stay a case of ours.
3. Prove "the weight fits, so no guard fails" apart from "this program's weight is at most H". The first is about the backend, once. The second is about each program, and a search over its call graph can find it for AnTT to check.
4. Their theorem is for a stack that is large enough. Ours also has the refusal at the start, where the kernel gives less. That part isn't in the paper.
5. Calls through a pointer: they have none in the analyzer. Our rule, that such a call may reach each routine of that kind, is our own to prove.

Before `printable-binary`, start with four functions. Main calls a helper that calls two different leaves, one with one argument and one with four. Compare the model with the emitted frames and with the estimate from `tools/stack-depth`.

### A model, checked by AnTT on 2026-12-25

The model assigns each function a local peak. Each call site gives a possible target and the depth at which it starts. A tail transfer replaces the current function. For each reachable function, a proposed bound has to cover both its own peak and the starting depth of each callee relative to the caller plus that callee's bound. Under those conditions AnTT proves that every finite prefix of a run stays within the root's bound, even if the run continues forever. If a reachable function can call itself at a positive extra depth, some run of the model reaches or exceeds any proposed limit. Whether the binary can follow that path is a separate question.

astra-rattle found two faults in the first version, and proved the first of them:

- It asked a number of functions that are never called, so an unused function that calls itself had a safe program refused. Now only main, and what a live function may call, needs a number.
- It charged a call by the function that makes it. A real call can cost more by its place: with four arguments, the stack pointer moves by 16 bytes and is checked before the call begins (`codegen/baseline/src/call.rt:198–205`, `refinement/lemmas/Calls/Entering.antt:226–241`). And the start of a function saves `rbp` before it checks its own size (`Opening.antt:343–357`). Now each place has its own depth.

To say something of machine code, it has to be proved that each guard and each touch of the stack stays within the depth that the model gives, call preparation included; that the list of live functions leaves none out; that every depth is a multiple that the calling convention allows; and that the start of the program is counted. The other ways to an abort or a fault (`Simulation.antt:169–176`) need proofs of their own.

### What the step from the model to machine code has to cover (astra-rattle, 2026-12-25)

- **The first guard or touch that is tried,** on each finite beginning of a run, before it succeeds. A proof that starts from a call that went well has missed the failure that we want to exclude: the room for the call's own preparation.
- The arithmetic of addresses, and what the registers hold.
- Each function and helper that a call through a pointer really reaches is listed for that place, at its depth. The live functions can only follow the calls that are listed.
- Ordinary drops, and work before an abort. A panic doesn't unwind (`rattle/docs/REFERENCE.md:438–442`), so nothing is needed for that.
- **Startup needs its own root.** The startup thunk in `codegen/baseline/src/statics/main_thunk.rt:37–44` needs 16 bytes measured from before its call, plus what `start_all` needs. It restores the stack pointer and jumps to main with the same return address. The model's `replace` step can express that transfer at zero extra depth. We still need to show that the emitted jump meets those conditions.

The estimate from `tools/stack-depth` can differ from the frame sizes. The tool allows 112 bytes per call and 48 per parameter for costs including thunks and argument slots (`src/frames.rt:14–19`). Compare the measurements from the object file with the corresponding parts of that estimate.

## Rattle has a tool for the size already (found 2026-12-24)

`rattle/tools/stack-depth` computes the deepest stack of a program from its MIR and its baseline objects, and prints the chain of calls. Every cycle of calls has to be listed with a bound, or it is refused. `compiler/cli/tests/recursion` holds the compiler itself to 4 MiB with it.

Nothing proves its answers, it trusts the listed bounds, and it covers a proved program only when built with `baseline = True`. A dev or O3 build may need more. So for step 1 it gives a number to compare with, and its walk over calls (instances, pointers, `dyn`, drops, threads) is a list of the cases that our relation has to cover.

## Say how deep a function may call itself (owner idea, 2026-12-24)

A function that calls itself would state a limit on its depth, in numbers or in terms of its arguments, and AnTT would prove it. Today a recursive function can prove that it ends, by a measure that gets smaller. That doesn't state a depth, and `tools/stack-depth` takes its limits from a list that nobody proves.

- With the proved frame sizes of step 1, depth × frame gives the stack for the recursion. So this is how recursion enters the theorem, after the first version without any.
- A limit has to be true of every input. Where the depth comes from the input, such as nested code or nested JSON, the function has to refuse deeper input, or keep its own list on the heap instead of calling itself. The declaration makes the compiler ask for one of the two.
- First use: the five recursive functions of the cost checker, whose limits are listed by hand now.
- Controls: a limit that is one too low is refused, and so is a recursion without a limit in a program that promises to stay within its stack.
