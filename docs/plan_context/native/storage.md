# One live byte, any legal address

[Storage](../../../lab/determinism/storage/src/Lib.antt) proves that this
MIR function returns the byte written through its alias, independently of
where the machine puts the local. This covers every byte value and every
logical budget. The independently captured programs write 3 and 4. A
different address can change private state without changing the result.

This is an opt-in experiment for one program shape in the upstream x86-64
MIR machine. The [restriction](../../../lab/determinism/mir/restrict.rt)
still refuses both inputs. [Actual amd64 calls](probes.md) show why the
logical resource rule needs its own implementation.

| Budget Q | Last decision | Cursor at stop | Outcome | Public events |
|---:|---|---:|---|---|
| 0 | Refuse frame after invocation | 0 | Stack overflow | Empty |
| 1 | Enter frame, refuse allocation before writing | 1 | Stack overflow | Empty |
| ≥ 2 | Enter, allocate, write twice, read, free, return | 0 | Return the second byte | Empty |

One logical byte accounts for frame bookkeeping. The sole storage operation
requests one byte aligned to one. Thus the maximum live charge is two.
The two aborts have the same upstream outcome. A private log retains their
distinct sites and prefixes. No public event or implicit unwind was added.
The fixed two-site policy would need revision for nested calls, dynamic
alignment, multiple locals or table reservations.

## Check the result

On amd64 Linux run `./dev storage` for the isolated proof, `./dev mir` for
fresh serialization and refusal checks, and `./test` for acceptance.
On ARM Linux and macOS, `./test` runs the same AnTT proof with native
checkers. Its target semantics still use `x86_64`. The ARM runs do not
compile this function for ARM.

The starting point was the [research snapshot](RESUME.md) at
`7d8c211fc`. All six [recovery digests](IMPLEMENTATION.md#what-the-two-images-contain)
matched. The two original diagnostic ELFs remain outside the trusted path.

1. [The corpus](../../../lab/determinism/mir/check) compiles
   [storage.rt](../../../lab/determinism/mir/storage.rt) and a copy with
   `*p = 4`. Both full streams must match separate SHA-256 digests.
   [The Lua reader](../../../lab/determinism/mir/extract.lua) walks record
   lengths and IDs, checks shadowing, framing and literal bytes. The
   application starts at file offset 3,246,688 after 10,149 core functions
   and 5,044 declarations. Its 115 bytes differ at zero-based offset 95.
   Hints and checksum also differ outside this record. Both compiler calls
   must reject the unsupported statement with status 1 and empty stdout.
2. [Input.parsed and changed_input](../../../lab/determinism/storage/src/Input.antt)
   consume the 13-byte header and whole application, including the packed
   function body. They recover type depth 128, the entry ID, all 11
   locals, empty generics and the ordered operations. Slot 1 owns the
   local. Slot 2 takes its address after initialization to 2. The second
   store uses slot 2. Slot 0 receives the reload through slot 1. No call
   or pointer escape occurs. The proof compares the actual application
   with a constructed MIR term. Source lowering, full core decoding and
   the Lua extraction are outside the kernel.
3. [Launch.linked_result](../../../lab/determinism/storage/src/Launch.antt)
   quantifies over earlier core code and the system call table. The
   entry ID must be absent from core. A successful static placement
   must leave one legal free byte. [Statics.quiet](../../../lab/determinism/runs/src/Statics.antt)
   discharges the cleanup premise from initialization. There are concrete
   witnesses for empty core and for a read-only byte at 4096. Both 4095
   and 4097 work with that same initial world. Address 4096 fails.
   A tag count on the captured stream found 561 static declarations.
   The concrete single-static witness is synthetic. Initialization of all
   561 real statics remains a premise for a full-stream launch claim.
4. [Cell](../../../lab/determinism/storage/src/Cell.antt) gives an exact
   world after each `perform_plain`. The fresh block ID is the original
   memory length. Allocation, stores, load and free update the sole
   thread's access history. Existing blocks remain the same prefix and
   the new contents change only at the addressed byte. A stale read
   after release gives `undefined`. Legal addresses are positive,
   satisfy `a + 1 < 2^64` and are clear of live memory. The empty case
   includes 1, 4096 and the largest legal start, 2^64 − 2.
5. [Proof.certificate](../../../lab/determinism/storage/src/Proof.antt)
   follows the real thread continuation for every `v < 256`. It requires
   the live world at both stores, at reload and at release. The audit
   reads actual steps in reverse chronological order. Halting discards
   memory, so a final outcome alone would lose this evidence.
   [Paths.Charge](../../../lab/determinism/storage/src/Paths.antt)
   restricts only successful or refused pushes. It does not select an
   address, value or answer. The induction excludes other operations,
   violations, spurious exhaustion and premature halts.
6. [Witness.complete](../../../lab/determinism/storage/src/Witness.antt)
   constructs a metered execution. [Agreement](../../../lab/determinism/storage/src/Agreement.antt)
   proves the exact outcome and log for every metered halt, validity
   of every finite prefix, absence of deadlock and termination under
   upstream fairness with no external wakeups. Arbitrary pauses remain
   possible. Fuel 13 bounds active steps in the proof and is independent
   of Q. For short paths the existential address in `exact` is unused.
   Only funded paths allocate. See `all`, `examples`, `agreement` and
   `terminates` for the entry points.

## Falsification and build isolation

[The harness](../../../lab/determinism/storage/check) checks 133
declarations across eight modules with 121 imported modules. It uses
`--no-cache` and the project's native nat, char and string extensions.
The checker reports 1,633 kernel items using native code across this
closure. Each mutation must change the file and fail at the named theorem.

| Negative controls | Count |
|---|---:|
| Wrong entry, length, original byte or changed byte | 4 |
| Missing update, wider write, wrong block or stale read | 4 |
| Wrong audit, fixed answer, wrong control or refusal site | 4 |
| Missing or extra charge, lost refund | 3 |
| Wrong static address or collision | 2 |

[The Nix unit](../../../nix/units.nix) reuses just the required fork
proof modules and manifests. [Boundary checks](../../../nix/boundaries.nix)
keep unrelated packed operations, native images and startup proofs out.
Editing the storage input invalidates the corpus and storage checks.
Editing agreement alone invalidates storage. Neither rebuilds the compiler.

## Time record

2026-12-21 EST, one agent with warm tools. Intervals overlap. They measure
development cadence. They are unsuitable as performance gates.

| Work | Estimate before work | Observed |
|---|---|---|
| Recovery | 3–10 min warm | 14:40:02–14:40:48, 46 s including review |
| Reader and lookup | 45–150 min with controls | 14:40:24–14:42:53, 2m29s to first proof. First failed check at 14:42:30. Changed stream proved at 14:54:22 |
| Empty memory | 2–8 h | 14:43:55–14:45:14, 1m19s. Allocation at 14:44:20 and release at 14:44:35 |
| Meter and agreement | 2–8 h | 14:45:14–14:51:05, 5m51s. Funded at 14:46:41, short at 14:47:08, universal step at 14:48:45 and existence at 14:49:35 |
| First controls and integration | Revised to 10–25 min | 14:51:12–15:06:48, 15m36s including an ineffective stale-read mutation caught by the harness, missing module roots and read-only source handling |
| Existing memory | 15–50 min additional | 14:56:46–15:04:29, 7m43s. Generic cell at 14:57:09, agreement at 15:00:03, static witness at 15:01:01. All byte values checked by 15:03:46. Uncached proof and 17 controls took 37 s |
| Native measurements | 5–15 min warm | 15:05:13–15:08:32, 3m19s through repeat of the documented procedure. First 80 trials took 2.73 s |
| Acceptance suites | 30–60 min amd64, 2–10 min per ARM host | ARM64 Linux `./test` 15:07:41–15:08:52 (**70.476 s**, 0.80 s uncached `Storage`, 17 mutations rejected twice); ARM64 macOS `./test` 15:07:35–15:08:52 (**76.880 s**, 0.86 s uncached `Storage`, 17 mutations rejected twice); amd64 Linux `./dev storage` 15:09:59–15:12:11 (**2m11.920 s** with launcher); amd64 Linux `./test` 15:27:37–15:50:25 (**22m48 s**, Verdict workspace `verdict.Eqm66YYl`, empty axiom allowances, packed decoded proof + controls, pilot/packed refusals); amd64 Linux `./dev --refresh mir` (**4m24 s**, confirmed both storage MIR digests and refusals) |

Both ARM suites checked the 133 declarations across 8 modules with 121
dependencies and 1,633 native-extension kernel items against `x86_64`
MIR semantics on native ARM64 AnTT; neither compiled this function for
ARM. On amd64 Linux, the full acceptance run re-verified `Storage`
uncached, both `pilot` and `packed` verdicts with no `--axiom` flags and
no `.verdict.axioms` files, packed amd64 decoding and negative controls,
and both storage corpus refusals (`app::main: unsupported statement`,
status 1, empty stdout).

The original ranges from [implementation](IMPLEMENTATION.md#5-regression-and-estimation)
included exploration. The exact small body and reuse of the reader,
finite-run argument and static initialization proof reduced that work.
For a similarly shaped one-block MIR example, allow 12–35 min of active
work (2–6 decoding, 3–10 memory, 3–9 agreement, 4–10 controls). Reprice
for new operations, escaping pointers or a changed ABI.

## Next proof boundary

The measured gap and logical Q are independent. A fully backed baseline
body can still return at Q = 1 if the caller never checks Q. The folded
body has no local limit check at all. [The checked amd64 model](probes.md)
(`lab/determinism/native-byte/`) now binds both linked images for both
stored values (`3` and `4`) to `Storage.Agreement` on funded runs
(`Q ≥ 2`, `gap ≥ 128`) and formally witnesses the missing logical
shortfall at `Q = 1` (`missing`, `missing_folded`, `missing_changed`,
`missing_folded_changed`, and `different` at `gap = 127`).

### Conditional amd64 model: estimates vs actuals

2026-12-21 EST, one agent with warm tools. Active work intervals exclude
the handoff pause and full acceptance suite waits.

| Work | Original estimate | Observed interval |
|---|---|---|
| Decode, memory, execution, funded bridge and byte lanes (initial prototype) | 20–65 min total (4–12 decode, 8–30 memory/guard, 8–23 comparisons/controls) | 15:10:39–15:16:17 (**5m38s**; decode 15:11:08, memory 15:11:38, run 15:12:21, funded bridge 15:13:35, byte lanes 15:13:52, 15 controls + probe 15:16:17) |
| Integration, value-4 bridge, offset/semantic controls, `capture` and Nix isolation | Included in 20–65 min | 15:58:35–16:04:16 (**5m41s** active work; 96 declarations, 17 AnTT controls in 26.7 s, 5 isolated Nix derivations including fresh `capture` and 80 sandboxed probes in 2m45.5 s; `./dev native-byte` 45.3 s and `./dev native-probe` 1m57.9 s at 16:04:46–16:07:29) |
| **Active total (excl. full suite)** | **20–65 min** | **11m19s** (plus 2m43s launcher checks) |
| Full amd64 acceptance suite (`./test`) | 30–60 min warm | 16:07:48–16:30:58 (**23m10s**, Verdict workspace `verdict.wz0Wg4IH`, empty axiom allowances, `Storage` 133 decls / 17 controls, `ByteCode` 96 decls / 17 controls, `native-byte-probe`, packed decoded proof + controls, pilot/packed refusals) |
| Logical precheck wrapper (amd64) + `x18`-free ARM64 live-byte routine & four-way bridge | 25–65 min active (8–20 amd64 wrapper, 10–25 ARM64 + four-way bridge, 4–12 Nix + focused checks, 3–8 docs) | 16:48:18–16:58:50 (**10m32s** active work through focused Nix checks: `ByteCode` 140 decls / 21 controls, 256 amd64 probes, `Leaf` 111 decls / 19 controls, identical 176-byte ARM64 ELF/Mach-O objects, 4 isolated derivations in 4m07.8s); full amd64 `./test` 16:59:24–17:23:49 (**24m24s**, Verdict workspace `verdict.QpR0SNSA`, empty axioms, 0 warnings); native `m4max` macOS baseline at `9a3794b39` passed all 7 checks in **97 s** |

The logical precheck and four-way cross-architecture agreement for one
live byte (`Q = 0` at cursor 0, `Q = 1` at cursor 1, `Q ≥ 2` funded) are
now proved across MIR, wrapped amd64 baseline, wrapped amd64 `-O3`
folded, and `x18`-free ARM64 ELF/Mach-O, while preserving the unchecked
amd64 counterexamples. Native ARM64 execution of `storage_test.c` still
awaits a run on ARM64 Linux and Apple Silicon macOS. The next proof
boundary is a **caller-visible output buffer** (a live store that
survives `-O3` optimization) across MIR, amd64, and both ARM64 ABIs,
followed by live-buffer SIMD (16-byte XOR + partial tails + overlap)
and Apple Silicon feature dispatch. Retain the paper's separate
estimates for startup, the loader, general ARM64 code generation, and
SIMD until there is comparable evidence.
