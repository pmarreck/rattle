# What the decompressor still needs from the cost proof

Use the [function list](decompress_requests.tsv) to find the B17 work for
a particular body. This is a planning snapshot of the original
[decompress](../../../rattle/examples/zlib/decompress/) with the
[faster codec](../../../rattle/examples/zlib/variants/faster/).
No row establishes that a function runs, terminates or fits a budget.

| B17 obligation | Direct, main | Caller only, main | Direct, cleanup only | Caller only, cleanup only |
|---|---:|---:|---:|---:|
| A. Stack storage | 60 | 88 | 1 | 1 |
| B. Tables at entry | 457 | 26 | 12 | 0 |
| C. Thread-local lookup or atomics | 41 | 192 | 2 | 8 |
| D. Page operations or exposed addresses | 5 | 158 | 0 | 8 |
| E. Platform I/O | 3 | 34 | 0 | 0 |
| F. Spawn sites | 0 | 0 | 0 | 0 |

A direct cell names the operation or counts its sites. A body marked
`caller` reaches a direct site through one or more calls and has none of
its own in that family. A dash means neither was found. A body can need
several rules. The last column asks for a no-spawn check in every body and
a proof from the program entry. Zero sites alone cannot supply that proof.

## Which proof to attempt next

Keep the letters tied to the function list. Work in dependency order.

1. Price ordinary calls on the linked bodies. Cover casts, wide arithmetic
   and every arm of a switch. Then use the actual type arguments and
   witnesses at entry (B17b). Check that each price can be used with that
   function's contract. Keep separate counts of bodies and instantiations.
2. Fix the unit of work before pricing loops. Prove stack scopes (B17a)
   alongside the loop rules in B13 and B14. A loop can return early while
   storage is still live. Check the peak before releasing it on that path.
3. Follow the allocator and the input and output paths through page
   operations (B17d) and platform replies (B17e). Prove the absence of
   thread creation from the entry point through cleanup (B17f).
4. Finish B17c on each linked program. An allocator built on `bump` may
   avoid the default heap's atomic loops. It still needs a rule for any
   thread-local lookup it reaches. Check that separately. Keep the atomic
   and retry proofs for the original program.

When the [allocator variant](allocator.md) links, rebuild the function
list for it. Compare both lists and use the variant's remaining calls to
choose the next rule. Merely subtracting the default heap's functions
would miss the replacement allocator and its cleanup.

## Reading the cases

- **A.** The 98 storage scopes on the main route and one in
  `os::thread_local::drop_if_any` use
  [stack allocation and release](../../../rattle/logic/semantics/denotation/src/Expressions.antt).
  Of these, 44 are in 23 of the 79 bodies in bytes, checksum, cli, codec,
  common, decompress, inflate and zip combined. Count release on early exits.
  The [scope reservations](../../../rattle/logic/semantics/denotation/src/Denotation.antt)
  `for_scope` and `end_of_scope` belong to `with_witness`. No such statement
  appeared. Passing a reservation through does not prove its space bound.
- **B.** [Table construction](../../../rattle/logic/semantics/denotation/src/Tables.antt)
  applies to 127 bodies with parameters and another 342 with terms alone.
  Even `common::tables::reversed_byte` needs the latter rule for its byte
  array. So does `common::code::impl-Code::find`. The two calls make
  `common::code::reverse` a caller only. Handle the terms case with the
  first real call, then cover parameter substitution and witness dispatch.
- **C.** Eight bodies look up thread-local storage. In the other 35,
  `load` and `store` mean atomic operations, `cas` means compare-exchange
  and a plus joins kinds in one body. All four fetch sites add, which the
  [MIR semantics](../../../rattle/logic/semantics/denotation/src/Denotation.antt)
  handles directly. Still check explicit loops and native retries under B18.
  `heap::stack::wait_for` loops on an atomic load. No fence, wait or wake
  intrinsic appeared.
- **D.** Mapping occurs in `heap::alloc::map_aligned` and
  `heap::mapping::fresh`, unmapping in `heap::alloc::kept::unmap` and
  `heap::mapping::release`, remapping in `heap::alloc::growing::remap`.
  No exposure request appeared. The [intrinsics](../../../rattle/logic/semantics/denotation/src/Intrinsics.antt)
  `addr` and `with_addr` neither expose provenance nor recover it.
- **E.** Include `core::panicking::report` alongside the Linux read and
  write wrappers. The [CLI](../../../rattle/examples/zlib/cli/src/lib.rt)
  reads until EOF or failure. A write of a nonempty slice to stdout
  that returns `Ok(0)` leaves the whole slice waiting. The current
  [exit contract](../../../rattle/examples/zlib/cli/specs/Filter.antt)
  treats zero as success. In a separate change, give this case a name
  and return status 1 while preserving the output prefix. Keep zero
  reads as EOF and preserve every other outcome in both programs.
  Test a partial write followed by repeated zero replies against both
  versions. Record the contract difference wherever the original
  program is described.
- **F.** Include callees selected through methods and the possible thread
  cleanup path. Refuse unresolved targets. Check the actual linked semantics
  for a spawn before relying on a single initial thread.

## Work at each prefix

These are proof targets. Let `N` count bytes received on standard input
and `W` bytes accepted on standard output by this point in the run.
Use the lengths of `bytes_in 0` and `bytes_out 1` in the
[exchange log](../../../rattle/library/std/specs/System/Io.antt).
For fixed nonnegative coefficients of this build, prove

- `steps ≤ a·N + b·W + c`
- `mem_bytes ≤ d·N + e·W + f`

The second meter counts explicit loads and stores. The same reply can
pay for subsequent work in both meters. It cannot pay for earlier work.
Check the balance before each operation. Preserve it through a pending
request. The [machine](../../../rattle/logic/semantics/machine/src/Machine.antt)
installs `await_reply` with the continuation of `system_call`. Add credit
in that continuation and prove it equals the change in the trace when
[perform](../../../rattle/logic/semantics/machine/src/World.antt) records
the reply. An error, EOF, an empty write or an unanswered request earns
nothing. Check a short read with a larger filled buffer. Only the count
returned earns credit. Require an independent limit on retries.

The [CLI invariant](../../../rattle/examples/zlib/cli/specs/Filter.antt)
says that output is empty or a prefix of the right output after EOF.
Combine it with [most_ratio](../../../rattle/examples/zlib/lemmas/specs/Ratio.antt)
to prove `W ≤ 1032·N`. Substitution then gives a work bound using only
input received so far, even on a pipe. The proof must cover invalid streams
and errors too. A bound on work through any finite prefix does not force
the host to answer or a stream to end.

[decode](../../../rattle/examples/zlib/decompress/src/main.rt) starts with
room for `4·N + 65536` bytes and doubles on a shortfall, using saturating
arithmetic. Prove that nine doublings suffice because `4·2^9 ≥ 1032`,
including zero input and saturation. Charge all ten possible scans and
the geometric sum of buffer sizes. The final attempt may use less than
the doubled size.

## Memory at each prefix

Keep the whole input and output buffers. The following proposed bounds
cover only their requested capacities in bytes. Let `R = 2^18` and
`G = 2^28` as in [read_input](../../../rattle/examples/zlib/cli/src/lib.rt).
A bound for the input capacity and one for its peak during copying are

| Input received | Capacity | Peak including the previous buffer |
|---|---:|---:|
| `N ≤ R` | `2R` | `2R` |
| `R < N ≤ G` | `2R + G` | `4R + G` |
| `N > G` | `4(N + R)` | `6(N + R)` |

The first growth adds 256 MiB. At any later growth the old length
`L < N + R` and the new length is `T = L + N`. Follow
[extend_zeroed](../../../rattle/library/std/src/vec/reusing.rt) through
[reserve](../../../rattle/library/alloc/src/vec/buffer.rt). When the old
capacity is less than `T`, doubling it can take the new capacity to
almost `2T`. Charge both live buffers during the copy. If the capacity
already suffices, carry forward its previous bound.

After EOF, truncating the input leaves its capacity allocated. Add at most
`min(room, saturating(1032·N))` for the current decode buffer. Compare that
sum with the copying peak. This cost can arise before any write, including
on invalid input. Prove that each failed attempt drops its buffer before
the next allocation and account for whatever the allocator keeps.

For the whole-program limit, also count helpers, rounding, allocator
metadata, other mappings, stacks and recovery space. Bound peak live
and retained memory separately. Distinguish requested bytes, mapped
bytes and pages touched. Check a configurable ceiling before allocating,
including the transient peak and space to refuse cleanly before any output.
A ceiling that permits refusal and a sufficient size that guarantees
success under stated conditions have different proof obligations.

## How to count

Start from `decompress::main` in the linked MIR. Walk both sides of branches
and all nested statements. Resolve direct calls and known methods with their
implementation arguments. Follow the function pointer in `heap::replace_ending`
to `os::thread_local::destroy` as a separate possible root. Keep bodies
already reached from main in `main`. This leaves 524 main bodies and 12
additional `pointer` bodies. Propagate each direct classification backwards
over calls in the 544 recorded contexts (1,245 call edges) before merging
by function. The pointer itself is not a call edge.

Recompute on a changed program, target or resolution rule. The source trees
for zlib and the library at this snapshot match revision `ec9698ad6a74`.
The inventory is a static reading of MIR. The release still needs an
independently reproducible link between the program, its requests and the
proofs for every prefix.

## B17b evidence from December 31, 2026

The private generator reproduced the linked cost proofs for 184 instances
of 156 functions out of 536. The reviewer confirmed the result. This
includes 21 of the 71 zlib functions. The decompressor as a whole still
needs a bound.

The next 46 candidates have 49 concrete instances. Of these, 36 have
empty or ordinary constraints, two require the caller’s borrow, three
need Copy and eight need other trait witnesses. Another 72 callers
reach 29 unsupported callees. Of those callers, 50 reach a callee that
makes calls and 24 reach a bulk operation. The groups overlap.

The reviewer replayed a proof of using an exported callee at the next
lower rank. AnTT rejected the original rank and a proof supplied at the
caller’s rank. We still need a metered call rule, evidence of export for
each callee and a family of bounds available at the required ranks.

A separate link checked `zeroed` and two instances of `drops_nothing`
with a shared entry proof. Both bodies have one assignment and a return
at uniform prices. The reviewer reproduced the result. The median extra
cost to verify `zeroed` was 3,316,977,095 instructions against 86,599,859
before. All three rounds exceeded the twofold limit. The whole verdict
grew by 1.33%. We stopped this approach. A later test with the full
tables found that the first entry accounted for most of the extra work.
It could not isolate the cost of the ordinary theorem.

On the original route, try the public functions `clone` and
`slots::values` at `u8` in one link with all 156. Stop at 150 handwritten
lines or if either function needs a special case. Then specify how to
compose bounds that depend on arguments, leaving the step unit open.
