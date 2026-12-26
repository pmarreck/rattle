# Memory limits for whole programs

Idea of the owner, 2026-12-25, with a design review by astra-rattle on the same day. Nothing here is built.

Every verified executable has a finite memory contract, services included. Nobody can write "unlimited". Running time is different: a service may run forever if it says so.

## Two questions, two guarantees

One executable can prove both.

1. **Sufficient at N(x)**: with N(x) bytes, no admitted run is refused or aborted for lack of memory. This includes the allocator finding room: enough free bytes in total don't mean that one block is large enough. So it needs a fixed arena with a proved placement, or a proved limit on fragmentation. For a stream, x has to be known or safely limited when the program starts. A limit in terms of input that is still to come can be a theorem, but it can't size a program at launch.
2. **Stays within N, can refuse**: at every moment, startup and cleanup included, the memory that counts is within N. The test comes before the allocation or before the stack grows. With 9 of 10 in use, a request for 2 is refused. The program recovers without allocating, from room kept inside N, and reports a distinct result. Writing the message can fail or hang, so the promise is the status, under stated assumptions about progress or with a write that can't block, and an attempt to report. The program states the minimum launch budget that it requires. Below that, the launcher refuses before entry. Refusing one request, dropping a cache entry or slowing the sender can be better than ending.

A program that always refuses meets the second one. So it also names work that it never refuses for memory, or its verdict says "cap only, no guaranteed workload". Correct results and progress are proved separately.

## What counts

For one linked build and target: which pools, which start conditions, inputs and host calls. Say whether the program's image and its arguments count. Count page rounding, allocator records and slack, the moment when a growing buffer exists twice, mappings that are kept, thread storage, live and suspended stacks, and the reserve for recovery. Reserved and resident memory are different. The kernel's caches and other processes are outside. The system has to honor what it granted: [Linux can overcommit](https://docs.kernel.org/next/mm/overcommit-accounting.html).

## How limits add up

P bounds the extra memory charged above the amount at entry, including the result. R bounds the net increase still charged on exit. Use nonnegative bounds for both. These are safe upper bounds. The worst cases of two calls needn't happen together.

- One call: the caller's live memory plus the callee's P, with the rest of the system accounted for.
- Two calls in a row: max(P1, R1 + P2) and R1 + R2, with the second one's bounds valid in every state that the first can leave. If the first leaves nothing charged, the larger peak is enough.
- k ≥ 1 calls, each with the bounds P and R: at most P + (k − 1)·R. With P = 100 and R = 60 that is 160 for two calls and 220 for three.

Freeing a Vec needn't give pages back. Late drops, error exits, allocator caches and globals can leave memory in use even if a function returns nothing. Callbacks need limits on overlap, on calling back in, and on what they leave behind in total. A limit on how often they run is one way, but a service may run one forever if each return restores a bounded state. Recursion needs a proved depth, through other functions too. For threads, add everything that can exist at once, sleeping ones included, and don't let two spend the same last bytes. Calls into C need a contract that counts memory, or the program gets no such verdict.

## What exists today

`space` in a cost clause is abstract local and frame space. The count is trusted, and there is no general limit for the heap or for retained memory. `retained` is only in the [design](design.md). `backend/refinement/behavior/src/Budget.antt` rounds requests for mappings and counts threads, but it only adds requests, so it isn't peak live memory.

## Order

1. One linked, single-threaded `printable-binary` with fixed buffers. Controls: a smaller stack, N − 1 against N (N − 1 has to fail only if the launcher enforces N, since a sufficient limit needn't be the smallest), a failed write of the message, and a version that always refuses.
2. An allocator. Controls: a buffer that grows, fragmented free room, results that are kept, and requests that overlap.
3. Opt-in first. Then required for a memory verdict on the whole program, and later the default for new executables. Older programs still build, without that verdict.

The verdict shows the best limit found (not "the smallest", unless that is proved), its units, assumptions and target, the stated budget and the difference. Unfinished code states a provisional budget, shown as not verified. It warns of preconditions that nothing meets, of unrealistic maximums and of constant refusal.

## Prior work

From a targeted search and not a survey: [CakeML's verified space costs](https://cakeml.org/oopsla20.pdf), [Resource Aware ML](https://www.raml.co/about/), and [SQLite's hard heap limit](https://www.sqlite.org/c3ref/hard_heap_limit64.html).

## Counting the heap and what a call leaves in use

Owner decision, 2026-12-25: this has to be added. It belongs in the [proof of the counting](proving_the_count.md) from the start. Adding it to `bounded.rt` alone would only make the trusted code larger.

astra-rattle tested calls that grow a `Vec`, ask for pages, or allocate through helpers, closures and drops, on 2026-12-25. The compiler refused them, so no wrong heap limit is known. That doesn't exclude every allocation: a bounded function that hands out a block of a pool that its caller provides was accepted, and some memory intrinsics are too. Today's `space` covers abstract local and frame space, with no general guarantee about the heap or retained memory.

1. Keep those cases as tests, each path by name.
2. The definition of what a run costs gets two more numbers at every prefix of the run: the peak of live memory, heap included, and `retained`, the net increase that is still charged when the call returns. Errors and cleanup count. Returning someone else's storage is not acquiring more.
3. The rules above for calls in a row, branches and loops, proved in AnTT together with that definition, and before any clause for an allocation is admitted. Recursion and closures after that.
4. The clauses. To decide: how the limit on the peak is written beside `retained`, how `space` keeps its present meaning, and whether leaving out `retained` means a proved zero or is refused.
5. Clauses for the allocator, then `Box` and `Vec`: capacity and not length, a growing buffer that exists twice, late drops and error exits.
6. Controls, each with a limit that is too low or left out and is refused, and a partner that passes: two calls that really reach 160, with 159 and 160. A result kept in each turn of a loop. A function that returns nothing and keeps memory in a global. A push that makes a Vec grow.
7. Real bytes for one target: the allocator's records and slack, and whole pages.
