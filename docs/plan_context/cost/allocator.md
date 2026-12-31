# A bounded allocator based on bump

Design for review, Linux amd64. Keep `heap` as the default and the unmodified
build as a benchmark. Describe the variant as **the original zlib code with
our own allocator**. Disclose the fallible callers and any change to the
CLI's zero-write contract. No implementation or verified limits yet.

## Two thread-local arrays

Start from the [upstream bump allocator](../../../rattle/library/bump/src/lib.rt)
and [its proofs](../../../rattle/library/bump/proofs/), preserving credit
and license notices. For positive size `s ≤ 16384` and alignment `a ≤ 4096`,
let `k(s,a)` be the smallest power of two at least `max(16,s,a)`.
Eleven heads point to singly linked lists. Eleven cursors each hold the
next fresh pointer and remaining bytes. This costs 264 bytes per thread
before TLS overhead. Size zero keeps bump's aligned sentinel and free is
a no-op.

Take a returned slot from its class head, or cut the next slot from that
class's zeroed chunk. Refill with one map when empty. Store the next link
in the first word on free, on the freeing thread. Move the entire slot's
ownership, including padding. No shared list, search or retry. Clear the
requested `s` bytes for a recycled zeroed request, charging `s` bytes of stores
plus the work of clearing. Fresh slots already have zeros.

Larger or over-aligned blocks get one mapping each. For `a ≤ 4096` use
the page-aligned base. Otherwise ask for `s + a + 7` bytes and save the
base pointer in the word before the aligned payload. Check arithmetic,
page rounding and the cap before asking. Free the exact mapping immediately.
Return `AllocError` on refusal. Resize preserves the old block on failure
and pays for overlapping blocks and the copy. Use fallible callers.

## Hand count for the four small paths

Count on paper with the [MIR rules](../../../rattle/logic/statements/src/Budget/Prices.antt).
A scalar operation costs one step and a word load or store costs eight
steps and eight bytes. The common 19 scalar operations allow two for zero,
four for the size and alignment gates, four for two maxima, eight for four
class comparisons and branches, and one head address. Count TLS and page
requests separately until their rules exist.

| Path | Scalar steps including return | Word accesses | Steps | Traffic | Scratch | Maps |
|---|---:|---:|---:|---:|---:|---:|
| Take head | 19 + 3 + 1 | 3 | 47 | 24 | 248 | 0 |
| Cut fresh | 19 + 3 + 1 + 2 + 4 + 1 | 5 | 70 | 40 | 320 | 0 |
| Refill and cut | 30 + 3 | 4 | 65 | 32 | 344 | 1 |
| Return slot | 19 + 1 | 3 | 44 | 24 | 224 | 0 |

The null test takes three steps for address, comparison and branch. A cut addresses the cursor, tests room,
advances the pointer and subtracts the slot size. A refill substitutes the
map result for a pointer load. Scratch in bytes allows one eight-byte word
per scalar and access, four arguments and one result per request, including
one TLS lookup. Dedicated allocation at page alignment or below uses six
routing steps, a null test and return (10 steps, zero traffic, 120 bytes
of scratch and one map). Free uses the six routing steps and return
(7 steps, zero traffic, 96 bytes of scratch and one unmap). Above page
alignment add two steps to branch, four to check and form the padded
size, eight scalar operations to align and locate the saved word, and a
word store on allocation. Free adds the branch, two additions to recover
the size, three operations to locate the word and a word load. These counts cover the proposed paths only. Derive whole
frame space and steps from emitted MIR, including wrappers, refusals, quota
checks, dedicated mappings and clearing, before claiming limits.

## Space on one thread

With chunk size `C = 65536` and simultaneous live-slot peak `p_k` per class,
small mappings total `Σ C·ceil(p_k·k/C)` after successful operations.
A fresh slot is needed only when every previous slot of its class is live.
Each class has less than a chunk of rounding. All class peaks can occur
in succession. Derive each `p_k` for `decompress` from a ledger that
adds a live slot after a successful allocation and removes it on free.
Track both slots while resizing. Report the peak in slots and in rounded
bytes per class, with the allocation sites that can overlap. An author
can supply an upper bound on those rounded bytes for each class.

Small mappings remain until process exit. Count touched
pages separately, at most the page-rounded frontier of each class plus
metadata. Add live dedicated mappings rounded to pages, transient overlap,
TLS and other [program storage](memory_limits.md). Prove safety for
cross-thread frees. Refuse this memory bound by name if a program can
spawn, since another thread can retain every block the first thread frees.

## Evidence before adoption

Of bump's 1,289 lines, keep the 14-line allowances file if the same
`Top` destructor suffices. Recheck all other 1,275 lines. First try to
generalize the proof for one cursor over its location and reuse it for
all eleven classes. Keep the
ledger interface. Rework backing, cell ownership, chunk cuts, methods,
thread transfer, initialization and drop. Test alignment, dirty reuse,
overflow, cap boundaries, refused maps, failed resize and thread transfer.

Compare `heap`, `bump` and this design on 23 files, 256 MiB of zeros and
of reproducible random input, PrintableBinary and mixed small lifetimes.
Try 4, 16 and 64 KiB chunks with `max(C,k)` for each class. Report output,
instructions, page calls, peak live, retained, mapped and touched bytes,
including losses. At first use publish the alternatives, tradeoffs and
measured linked counts against the reference's 536 bodies and 93 loops.
