# Can the encoder afford one more read?

Give PrintableBinary a single space and a three-byte output buffer.
The [encoder](../printable_binary/src/main.rt#L1129-L1158) reads one
byte and writes the visible space `␣` as three UTF-8 bytes, `E2 90 A3`.
That uses all four bytes of traffic allowed for this input.

Reading the same byte again leaves the output unchanged. A round-trip
test would miss it. Try this change in the loop.

```diff
     while i < n {
+        let _observed = input[i];
         let g = encode_byte(input[i]);
```

The [test](../printable_binary/cost-controls.sh) makes this change
in a copy. It requires two failures. The compiler calculates five
bytes per input byte, above the declared four. Independently, AnTT
cannot accept the equality between five and four in the proof.
An optimizer could remove the read later. These counts describe
Rattle's intermediate code (MIR).

## Read one row

Open [PrintableBinary](pb3b.tsv)
as text. Read each limit for **one call** in the x86-64 Linux MIR interpreter.
Here `n` is the number of input bytes.

| Function | Promised steps | Promised traffic | What AnTT proved about the count |
|---|---:|---:|---|
| `pb3b::encode_slice` | 300 × n + 28 | 4 × n bytes | Both limits hold |
| `pb3b::decode_slice` | 1,110 × n + 75 | 4 × n bytes | Both limits hold |
| `pb3b::decode_glyph_slice` | 1,280 | 3 bytes | At most 176 steps and 3 bytes |
| `pb3b::decode_glyph` | 1,384 | 3 bytes | At most 280 steps and 3 bytes |

The encoder takes fewer than 1,000,000 input bytes and needs room for
`3 * n` output bytes. The decoder takes fewer than 3,000,000 input bytes
and needs room for `n` output bytes.

For the two loops, `events` says `loop` and both `step_limit` and
`mem_bytes_limit` say `proved`. The [proofs](../printable_binary/proofs/Rows.antt)
cover every prefix of a call, even if it later faults. Traffic counts
bytes requested by explicit loads and stores, including failed requests.
It tells you nothing about how much memory you need at once.

The two glyph rows say `joint`. The same proof covers the steps and
bytes, including calls to helpers. Report version 3 adds `traffic`,
the automatic byte count through cleanup. The 52 `no-access` rows
have zero traffic. A loop has a dash in that column because its bound
depends on the input length. Read `mem_bytes_limit` to find out whether
AnTT proved the bound.

All 56 functions with limits have proofs for steps and traffic. This
link uses a sliced `core`. Four modules remain unproved,
`any-outline-unproved`, `mem-unproved`, `object-unproved` and
`slice-disjoint-unproved`. No call from those 56 reaches a function
body in the four modules. The call graph alone cannot rule out reliance
on their types or specifications.

`checked` means the count still depends on the compiler. This includes
every space limit. PrintableBinary puts no cost limit on `main`. This
report gives no bound on processor instructions, elapsed time, heap
use or native stack use. The compiler selects the functions and prints
the rows. A copy of a report alone cannot verify either step.

## Reproduce the report

Run `./test` from the repository root on x86-64 Linux. It runs
[check-costs](../check-costs) and compares the report byte for byte
with the file here. To keep the intermediate files, use a checkout
with the [compiler built from source](../../../rattle/README.md#building-from-source),
Bazel, LuaJIT and GNU command-line tools. Choose a new output directory.

```bash
export PATH="$PWD/rattle/build:$PATH"
mkdir -p .work
(cd rattle && bazel build --jobs=4 --define=checked=off \
    //bazel:checked_linux_logic //library/core //tests/prover:bounded_test)
bash lab/codec/check-costs .work/codec-costs
```

Check the exit status. A full run also replaces a proof with the number
one, adds a requirement for a different helper body and links a caller
with a library that keeps both slice functions private. The extra requirement passes the
local proof but fails at the link. The private functions must pass both.

The report marks the nine sliced `core` rows `not-examined` because it
doesn't check their own limits. The [four callers of slice length](../../../docs/plan_context/cost/proving_the_count.md#what-the-printablebinary-report-covers)
include its two steps and zero bytes in their bounds.
The [original Rattle zlib](../../../rattle/examples/zlib/)
has no cost clauses yet.
