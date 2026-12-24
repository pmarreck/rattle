# Reproducing the experiments

Start with a full clone on x86-64-v3 Linux with Nix flakes, user namespaces
for the Bazel FHS wrapper and a kernel suitable for the runner (Linux 6.7
or later). Use only these trusted examples. Run `./build` for the
compiler and `./test` for the fork checks. A bare `nix build` selects the
reference bootstrap. The build and checks require substantial RAM and disk.
Allow network access for pinned fetches and Bazel repository resolution.
Use a disposable machine for code you do not trust.

On ARM64 Linux and macOS use `nix build .#antt` and `./test` for the
[standalone checker and native SIMD tests](plan_context/arm/results.md).
The commands below use the amd64 Linux toolchain.

## Editing one component

Run `./dev effects` for the standalone effect policy, for example. The first
run provisions only the required tools. Later invocations reuse the links
in `.nix-out` and read live files, including edits outside the Git index.
Use `./dev --refresh effects` after a change to those tools or the Nix
configuration. To provision the common tools together, run
`./dev prepare`. The MIR filter provisions compiler libraries separately.
The pilot and SIMD example use the Rattle compiler selected by `./build`.

| Command | Scope |
| --- | --- |
| `./dev codec` | Map, differential checks, Rattle table and specification |
| `./dev growth` | Isolated profile, exact work and scaling controls |
| `./dev effects`, `./dev schedules` | Toy effect policy or bounded scheduler |
| `./dev proofs` | Standalone AnTT checks and negative controls |
| `./dev domain` | [Scalar and packed MIR proofs](plan_context/domain/results.md) and five negative controls |
| `./dev rules` | [General MIR rule/DAG determinism (`pointer_size`-only), static stack bounds, `Cost` monoid, `MemLoop` & `Rules.Machine`](plan_context/rules/results.md) and controls |
| `./dev runs` | [Serialized MIR, decoded amd64 execution](plan_context/transport/results.md), [startup bounds](plan_context/transport/launch.md) and 30 controls |
| `./dev storage` | [Live-byte MIR proof](plan_context/native/storage.md), linked static memory, exact refusal sites and 17 controls |
| `./dev native-byte` | [Decoded amd64 live-byte proof](plan_context/native/probes.md), executable precheck wrapper and 21 controls |
| `./dev native-probe` | Independently capture both amd64 live-byte image pairs, check spans/offsets and run 256 stack/canary probes |
| `./dev arm64-codegen` | [Proofs about a model of the AArch64 lowering, byte storage, bounded loops and `Cost`](plan_context/arm64/compiler.md) and controls |
| `nix build .#checks.x86_64-linux.arm64-emit` | [Compiler-emitted MIR-to-AArch64 backend](plan_context/arm64/compiler.md) (tested, not verified: fixtures for Mach-O and ELF, refusal controls and emitter mutants) |
| `./dev x64-codegen` | [Proofs about a model of the x86-64 lowering, byte storage, bounded loops, `Cost`, and the agreement of the two models (`CrossArch` + `CrossArchMem`)](plan_context/transport/x64_compiler.md) and controls |
| `nix build .#checks.x86_64-linux.x86_64-emit` | [Compiler-emitted zero-guard MIR-to-x86-64 backend](plan_context/transport/x64_compiler.md) (tested, not verified: native ELFs without libc, refusal controls and emitter mutants) |
| `./dev metal PATH` | Check both complete amd64 XOR routines in a linked ELF without executing it |
| `./dev machine` | Two trusted arithmetic examples, native and modeled |
| `./dev policy` | Build fallback and tool selection tests |
| `./dev mir` | Typed restriction, emitted programs, stack probes and refusal controls |
| `./dev trial --only glyph` | Quick pilot proof trial, optional prefix |
| `./dev pilot` | Incremental Bazel build and execution |
| `./dev simd` | [Packed XOR](plan_context/simd/results.md) Rattle contracts and executable |

For an immutable component check use e.g.
`nix build --no-update-lock-file --max-jobs 1 --cores 2 --no-link .#checks.x86_64-linux.codec`.
The commands through `./dev mir` have matching Nix check names, except `metal`, and `native-probe`, whose check is `native-byte-probe`. Stage new files in
Git before asking Nix to include them. The `boundaries` check tests input
membership and `locks` exercises both upstream model checks on a mutation.

The last three commands serialize access to a private Bazel workspace keyed
by checkout, compiler path, Bazel launcher and workspace script. Run
`./build` after compiler edits to switch to a new toolchain. Check the
printed compiler path. Avoid simultaneous source edits during verification.
Use `./test` for acceptance. It has a fresh output root, separate proof
cache, verdict action checks for both binaries, a packed instruction check,
two failing pilot controls and a false SIMD implementation.

## Inspecting a linked binary

Use the directory printed after `Verdict workspace` by `./test` as `WORK`.
Run `./dev metal "$WORK/rattle/bazel-bin/packed/packed"` from the repository
root. This checks both complete functions and requires the checker to
reject two changes to the machine code and one to the modeled return
register. It reads the ELF without invoking the program. See the
[false positive and proof boundary](plan_context/metal/results.md).
The [ARM check](plan_context/arm64/results.md) compares both object formats
on amd64 and inspects linked executables on the corresponding ARM hosts.

## Opt-in MIR restriction

Use this experimental compiler only with trusted examples. It takes one
Rattle file on stdin, links against core, and writes an **unproved**
x86-64 Linux executable to stdout on success. Check the exit status
before using the output. The ordinary compiler retains its full language.

```sh
mkdir -p .work .nix-out
nix build --no-update-lock-file --max-jobs 1 --cores 2 .#deterministic -o .nix-out/deterministic
work=$(mktemp -d "$PWD/.work/example.XXXXXXXX")
.nix-out/deterministic/bin/deterministic <lab/determinism/mir/shared.rt >"$work/example" &&
  chmod +x "$work/example" && "$work/example"
echo "$?"   # The example returns 42
```

The filter requires `main() -> u8`. It checks both arms of conditionals
and follows direct calls before baseline generation. See the
[scope, refusal cases and timings](plan_context/mir/results.md).
Use `./dev mir` to test an edit to the rule or the fixtures, or
`./dev --refresh mir` when its compiler dependencies have changed.
This tool uses the reference compiler, built from this fork's sources.
The standalone `answer.rt` case also checks the linked main, stack guard,
trap and exit sequence, then rejects a changed conditional branch.
The [nested-call case](plan_context/transport/results.md) checks the serialized
application and all three linked functions. It runs 18 stack probes and
six more that inspect writes on failure. Ten [startup cases](plan_context/transport/launch.md)
fix the initial gap and selected stack size, including two combinations
observed in actual failing launches.

`./dev mir` also checks two complete MIR digests for the live-byte
experiment and compares both application records with the AnTT inputs.
Both programs must still be refused with empty output. `./dev storage`
checks the MIR proofs without rebuilding the compiler. `./dev native-byte`
checks the decoded amd64 model and funded equivalence against MIR, and
`./dev native-probe` independently captures the four diagnostic ELFs,
verifies their spans and offsets against `Image.antt`, and runs 256
[amd64 stack probes](plan_context/native/probes.md) (80 unchecked, 176 wrapped) showing how the
native cutoffs differ.

## Bootstrapping

`./build` tries a locally retained stage 5 compiler from the original
release. It verifies [the binary digest](../nix/seed.sha256) before
importing it and again inside the stage 1 sandbox. The
[fixed Nix input](../nix/seed.nix) also pins its executable mode. This
path trusts that compiler to compile the new bootstrap executable.
Stages 2 through 5 still run, including the full directory comparison.
There is no download of a previous compiler from a project URL.

If the seed is missing, differs or the seeded path fails, the driver
uses the reference path. Use `./build --seeded` to require the shortcut
or `./build --reference` for a suspect result, a new checkout or a change
that the old compiler cannot handle. A matching reference result can
supply the initial seed. A newly edited compiler cannot silently replace
the pin. Compare `.nix-out/rattle/bin/rattle` with a separately linked
`nix build .#rattle -o .nix-out/reference` before trusting a changed
toolchain. A fixed point alone cannot detect a consistently wrong seed.
`./test` always selects the reference derivation.

## Source and cache boundaries

The original release is r1-3237c1. Verify its identity with
`git rev-parse 3237c1496bb7566637d2bacf51c67d8c984d4e56^{tree}`
and compare with the tree recorded in the [plan archive](PLAN_LOG.md). The fork changes files under
`antt` and `rattle`, including the prover. Use `git diff --stat 3237c1496bb7 HEAD --
antt rattle` to list them. Never bootstrap over a working tree. Upstream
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

These are input-addressed builds. The [source filters](../nix/sources.nix)
separate the checker, Lean model, early compiler and optimized compiler.
Rattle examples, tests and documentation bypass all four. MIR edits
affect every compiler stage because of the compiler source hash. The
optimization profile enters at stage 4. A new stage starts with a fresh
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
Zig, C and Rust CLIs agreed on the frozen SHA-256 in lab/codec/check and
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
