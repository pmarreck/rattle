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
