# Reproducing the experiments

Start with a full clone on x86-64-v3 Linux with Nix flakes, user namespaces
for the Bazel FHS wrapper and a kernel suitable for the runner (Linux 6.7
or later). Use only these trusted examples. Run `./build` for the
compiler and `./test` for the fork checks. A bare `nix build` builds the
same compiler. The build and checks require substantial RAM and disk.
Allow network access for pinned fetches and Bazel repository resolution.
Use a disposable machine for code you do not trust.

## Source and cache boundaries

The original release is r1-3237c1. Verify its identity with
`git rev-parse 3237c1496bb7566637d2bacf51c67d8c984d4e56^{tree}`
and compare with the tree recorded in PLAN.md. Use `git diff --exit-code
3237c1496bb7 HEAD -- antt rattle skills x86-model LICENSE NOTICE` to
check the preserved paths. Never bootstrap over a working tree. Upstream
bootstrap.sh clears old stage folders.

The Nix derivations reuse the upstream functions in bootstrap/steps.sh.
They trust the Rust nightly components dated 2026-08-15, Cargo.lock
checksums, the upstream allocator substitution and linker wrapper, the
reference compiler and all generated logic and model inputs. The Cargo
build uses vendored inputs offline. The model and syscall tables retain
their upstream hash checks. The only scheduling edits in the sandbox
bound the background jobs and replace CPU-count discovery. The checked-in
optimization profile stays fixed. The proof and executable trust boundary
is described in [the bootstrap notes](../rattle/bootstrap/README.md)
and [the threat model](../rattle/docs/THREAT_MODEL.md).

The Cargo manifest under `rattle/bootstrap/image` is a template.
`lay_out_image` copies it into a private workspace and links the
tracked AnTT and facade sources beside it. A portability check that
resolves dependencies beside the template can incorrectly report six
missing crates. All six are under `antt/crates` in the checkout.

| Nix output | What is reused |
| --- | --- |
| antt | Static musl checker built from the release |
| stage1 | Reference-built compiler, without the writable proof cache |
| stage2 | First full compiler and shared AnTT image |
| stage3 | Development compiler |
| stage4 | Entire optimized output directory, for comparison |
| rattle | Stage 5 executable only after recursive equality with stage 4 |
| bazel, x86 | Separate Bazel 9.3.1 environment and Lean 4.33.1 build |

These are input-addressed builds. The shared source filter excludes lab
edits but conservatively invalidates all compiler stages for a change to
any of the three upstream code trees. A new stage starts with a fresh
cache and regenerates its small inputs. Store substitution trusts its
producer. A repeated cache hit is no rebuild. To force independent work
on a previously realized stage use `nix build --rebuild .#antt --cores 2
--max-jobs 1` and repeat in order for each stage. Rebuilding just the last
stage reuses its predecessors. Content-addressed reuse across changed
inputs and remote retrieval remain unqualified.

Bazel checks a separate snapshot with a new output root, the committed
module lock in error mode, and no prechecked release proofs. Fetching
repositories is a distinct trust step outside the Nix sandbox. The
immutable Nix check covers the local theory and controls and requires
the tools to build. The full entry point additionally exercises fresh
profiling, the native host shim and the whole-program verifier.

## Bytewise contract

[PrintableBinary](https://github.com/pmarreck/printable-binary/tree/2a876f2300b9dfe9e08f478835b62c9db3db738f)
supplies [the table](../lab/codec/character_map.txt) and its
[MIT license](../lab/codec/LICENSE). Table SHA-256 is
`47fc27044b11e3db9f915f6686d27bd42f3ed80d28fb06647b5736e840637094`.
Read the first token of each nonempty, non-comment line in byte order
starting at zero. Each glyph is one UTF-8 scalar. There are 66 one-byte,
162 two-byte and 28 three-byte entries. The wire language consists
exactly of their concatenations. The empty string is valid. Reject
whitespace, nonmembers, overlong encodings and incomplete suffixes,
even after a valid prefix. No normalization, passthrough or tags.

The Lua encoder indexes by byte. The decoder builds a prefix-free trie,
fails at the first missing edge and accepts only at its root. It never
returns a decoded prefix on failure. The suite covers all raw inputs and
wire inputs through length two, all glyph prefixes, selected longer
malformed inputs, and the sequence of all byte pairs in lexicographic
order. The latter has 131072 source and 242688 wire bytes. Independent
Zig, C and Rust CLIs agreed on the frozen SHA-256 in lab/check and
decoded that stream exactly. The table is shared, so agreement cannot
establish the correctness of the format itself. The command-line tools'
permissive decoding policies are outside this strict contract.

The AnTT model generates a distinct constructor per byte and checks
prefix removal for each constructor with an arbitrary tail. Its decoder
is a fuel-bounded candidate followed by exact re-encoding validation.
Theorems about this model need a separate refinement argument to apply
to the Lua trie.

The Rattle pilot packs glyphs into big-endian words. It expands the
words on encode and scans the table for each accumulated prefix on
decode. It rejects zero, an unmatched three-byte prefix or a partial
final word. The standalone bridge substitutes native imports for the
Rattle prelude and checks the rest of the specification verbatim. It
checks the spelling and consumption of every glyph with arbitrary tails
and proves recovery by induction on sequences. This does not establish
prelude equivalence, an executable verdict or the converse for every
malformed wire in this second decoder.

## Work and independent controls

For n source bytes and m wire bytes, charge one forward lookup per byte
and one trie transition per wire byte. The target bound is n + m ≤ 4n.
A malformed wire requires at most its length in transitions. The
mathematical cost is for the table and trie algorithms, not the proof
model's search through literals. It omits table setup, allocations, string
copies, cache behavior and the probes themselves. No bound on MIR
steps, retired instructions or CPU time follows from this accounting.

The pinned profiling engine discovers the two Lua functions and checks
the declared workloads in profiling.json. The test creates isolated
history, accepts a fixture only after confirming the independent exact
counts, then checks the growth ratios and fixed budget. An extra probe
per iteration preserves scaling and breaks the fixed budget. A nested
probe loop breaks growth. These instrumented controls can miss an
unprobed operation. This is neither durable performance history nor
machine-checked instrumentation. The inventory covers the Lua codec,
excluding proof generation, the schedule harness and Rattle sources.

For other languages, keep the contract fixed through optimization.
Make state, failure and termination explicit. Exercise a concrete caller,
pair a correct case with a defect that preserves syntax, and verify that
the intended assertion detects the defect. A round trip can survive two
matching mistakes. Keep independent known answers and test the accepted
language in both directions. Report the proof mode and trusted layers
alongside results. A verifier can accept the wrong statement.

The Rattle algorithm has a separate cost. The bridge charges the
comparisons in a first-hit scan, including all misses, and mirrors the
zero and oversized-prefix exits. Structural induction bounds the count
by 256m on every wire and 768n for an encoded source. The lookup
contract describes the returned value. It does not yet force an
implementation to use only this many comparisons. A second search or
unrelated computation could satisfy the same contract.
