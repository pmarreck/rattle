# The same source gave different stack cutoffs on amd64

For [the live byte](storage.md), **the baseline takes its overflow trap at a
127-byte gap and returns at 128. The folded body returns even at zero.**
These are measured function calls with synthetic callers on amd64 Linux,
2026-12-21. A gap is pre-CALL RSP minus R15. Both callers have real backing
for all writes. Neither passes a logical quota. A native guard cannot by
itself implement the [two-site MIR rule](storage.md).

[The checked amd64 model](../../../lab/determinism/native-byte/src/Lib.antt)
(`ByteCode`, 140 declarations across seven modules) binds both linked
images for both stored constants (`3` and `4`) to the
[MIR storage proof](storage.md), both unchecked (exposing the shortfall)
and with an executable 33-byte logical precheck wrapper:

- **Decoded model and byte memory.**
  [Image](../../../lab/determinism/native-byte/src/Image.antt) carries the
  exact linked spans and relative offsets (`start = 617, trap = 640` for
  baseline; `start = 537, trap = 560` for `-O3`).
  [Decode](../../../lab/determinism/native-byte/src/Decode.antt) checks
  signed displacements, relative CALL/JL targets, and instruction lengths.
  [Memory](../../../lab/determinism/native-byte/src/Memory.antt) tracks
  individual bytes and all eight little-endian fragments of symbolic stack
  words with fail-closed torn reads (`torn`).
  [Run](../../../lab/determinism/native-byte/src/Run.antt) executes CALL,
  body, return, and exit or trap with exact read/write logs (`baseline`,
  `folded`, `control`, `changed_return`).
- **Unchecked shortfall (preserved counterexamples).**
  [Bridge](../../../lab/determinism/native-byte/src/Bridge.antt) proves
  signed `JL` agrees with `128 ≤ sp - floor` under `Backed sp floor`
  (`compare`). For every funded MIR execution (`Q ≥ 2`) and backed native
  call (`gap ≥ 128`), both the baseline and folded images agree with the
  exact MIR outcome and empty public event list (`funded` for `3`,
  `funded_changed` for `4`), while separating physical bytes by code base,
  pre-call RSP, and incoming RBP (`owners`, `links`, `folded_link`,
  `byte_only`, `early`, `erased`, `untouched`). At `gap = 127` the two
  images diverge (`different`). At logical `Q = 1`, neither an unchecked
  baseline call (`missing`, `missing_changed`) nor the unchecked folded
  body (`missing_folded`, `missing_folded_changed`) produces the MIR
  `stack_overflow` outcome.
- **Executable logical precheck and four-way ARM64 agreement.**
  [Wrapper](../../../lab/determinism/native-byte/src/Wrapper.antt) decodes
  a literal 33-byte x86-64 precheck placed at `image.start - 33` right
  before the unchanged linked `caller` / `tail_call` span. Checking
  unsigned `%rdi` (`Q`) against `1` and `2`, it exits `254` (`at_frame`,
  cursor `0`) on `Q = 0` and `255` (`at_cell`, cursor `1`) on `Q = 1` with
  zero stack writes (`zero_writes`), and jumps to `image.start` for
  `Q ≥ 2`. `wrapped_agrees` and `wrapped_agrees_changed` prove agreement
  across **all** `Q : ℕ` between MIR, wrapped amd64 baseline (`gap ≥ 128`),
  and wrapped amd64 `-O3` folded (any `gap`) on `Outcome`, empty events,
  logical refusal site, and MIR cursor.
  [ARM64 Storage](../../../lab/arm64/src/Storage.antt) and
  [LiveBridge](../../../lab/arm64/src/LiveBridge.antt) (`Leaf`, 111
  declarations across eight modules) add a hand-written `x18`-free
  AArch64 routine ([storage.s](../../../lab/arm64/storage.s), identical
  176-byte ELF and Mach-O text sections for `3` and `4`) taking `(x0 = Q,
  x1 = gap)`, proving byte-level memory isolation (`other_bytes`,
  `zero_writes`), physical backing separation (`arm_physical_short` at
  `gap < 16` returning `258`), and four-way agreement (`four_way`,
  `four_way_changed`) across MIR, wrapped amd64 baseline, wrapped amd64
  folded, and ARM64 ELF/Mach-O for every `Q : ℕ`.
- **Scope and assumptions.** This remains a restricted symbolic
  stack-depth model covering the linked spans and hand-assembled wrapper /
  ARM64 leaf under explicit assumptions on stack backing, non-wrapping
  addresses, immutable code mappings, instruction semantics, and
  `exit_group`. There is no verified ELF/Mach-O loader, startup, general
  ARM64 compiler, or full process proof. On amd64 Linux, the ARM64 check
  cross-assembles both targets and checks all proofs and 19 refusal
  controls; native execution of
  [storage_test.c](../../../lab/arm64/storage_test.c) requires an ARM64
  Linux or macOS host.

| Measured gap | Baseline | Folded |
|---|---|---|
| 0, 1, 2, 127 | Trap, shell status 133 | Return the stored value |
| 128, 129 | Return the stored value | Return the stored value |

The CALL writes the return link at depth 8. The baseline saves RBP at
depth 16 before checking depth 16 + 112 with a signed comparison. On
success its deepest write is the byte at depth 120. The two pointers to
it sit at 48 and 56. The result is copied through depth 40. The folded
function uses just the return link. These statements follow the
[linked disassembly](IMPLEMENTATION.md#what-the-two-images-contain).
The table tests their predictions.

## What ran

The harness verified the four full ELF digests and compared the selected
section bytes with the file offsets in the executable segment. Neither
ELF pair had relocations in the inspected builds. It then linked those
spans into its own test programs. It never launched the four diagnostic
ELFs. There are two source inputs, two stack shifts (0 and 256), two
compiler settings and six gaps. All 48 runs preserved the original CALL,
body, exit path and overflow trap at their original relative distances.
The baseline trapped 16 times. The other 32 calls exited with 3 or 4 as
predicted. An additional 32 runs on those returning paths kept the CALL
and body but redirected the continuation to check RAX, RBP, RSP, return
link and final contents of 160 stack bytes. All passed. The test checks
final bytes. It cannot observe a transient write that is later undone.

These are trusted positive test inputs. The changed input comes from
compiling a second source. No corrupted image is executed. The host
provides stack space and the default trap response. The original process
entry, loader, auxiliary vector, signals and OS failure behavior are
outside this test.

## Repeat the measurement

The capture, probe and AnTT proof are automated and isolated in Nix
([nix/native-byte.nix](../../../nix/native-byte.nix),
[nix/units.nix](../../../nix/units.nix),
[nix/boundaries.nix](../../../nix/boundaries.nix)):

- `./dev native-byte` (or `nix build --no-link .#checks.x86_64-linux.native-byte`)
  runs [lab/determinism/native-byte/check](../../../lab/determinism/native-byte/check):
  uncached AnTT verification of all 140 declarations in `ByteCode` (7
  modules, 126 dependencies, 1,775 native-extension kernel items) plus
  21 semantic negative controls (rejecting Parse/Layout/Scope errors and
  requiring failure inside each named theorem). ARM64 Linux and macOS
  include the same standalone AnTT proof check (`checks.aarch64-*.native-byte`).
- `./dev native-probe` (or `nix build --no-link .#checks.x86_64-linux.native-byte-probe`)
  independently builds the four diagnostic ELFs via
  [lab/determinism/native-byte/capture](../../../lab/determinism/native-byte/capture)
  (confirming both MIR digests and both `MIR_FILTER` refusals, keeping
  the diagnostic ELFs non-executable) and runs
  [lab/determinism/native-byte/probe](../../../lab/determinism/native-byte/probe).
  The probe checks all four ELF SHA-256 digests, `app::main` and
  `_overflow` symbols, executable segment bounds, zero relocations, exact
  byte spans and record offsets (`start`, `trap`) against
  [Image.antt](../../../lab/determinism/native-byte/src/Image.antt), the
  33-byte assembled precheck against
  [Wrapper.antt](../../../lab/determinism/native-byte/src/Wrapper.antt)
  (including offline byte-corruption and shifted-offset negative checks),
  and executes 256 synthetic-caller trials (80 unchecked + 176 wrapped,
  including 48 zero-stack-write 160-byte canary checks on `Q = 0` and
  `Q = 1`).
- `nix build --no-link .#checks.x86_64-linux.arm64` (or `./test` on ARM64
  Linux / macOS) checks `Leaf` (111 declarations across 8 modules, 139
  dependencies, 2,050 kernel items, 19 semantic refusal controls),
  cross-assembles identical ELF and Mach-O objects for `xor.s`,
  `shared.s`, and `storage.s` (176 bytes), and on native ARM64 hosts
  verifies linked executable bytes and runs all 84 live-byte + 32-byte
  stack canary trials in [storage_test.c](../../../lab/arm64/storage_test.c).
- Source boundaries keep `capture` separate from `probe` and the AnTT
  proof, and keep all three scripts out of compiler inputs.

To run the same measurement manually outside Nix, use the Bash procedure
in [recovery](IMPLEMENTATION.md#0-recover-the-exact-input) through both
builds, keeping its variables in the same shell on an amd64 Linux host
with GNU binutils. Run the following in a subshell at repository root.
Only the freshly created directory is used for outputs.

```bash
(
set -euo pipefail
other=$(mktemp -d "$work/other.XXXXXXXX")
sed 's/\*p = 3;/\*p = 4;/' "$work/main.rt" >"$other/main.rt"
tar --format=ustar --dereference --hard-dereference -cf - -C "$MIR_CORE" src -C "$other" main.rt |
  "$MIR_FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core >"$other/input.mir"
proof=lab/determinism/storage/src/Input.antt
luajit lab/determinism/mir/extract.lua "$other/input.mir" "$proof" control
echo "$(sed -n 's/^-- CONTROL SHA256 //p' "$proof")  $other/input.mir" | sha256sum -c -
"$work/plain" compile --unproved --baseline <"$other/input.mir" >"$other/baseline.elf"
"$work/plain" compile --unproved -O3 <"$other/input.mir" >"$other/optimized.elf"
cd "$other"
set -- "$work" "$other"
ulimit -c 0
export LC_ALL=C
expected() {
  case $1:$2 in
    baseline:3) echo 3192363801da3fde9c9bfefa9acee64675aedf5924ef0ee72fd1caa3a3269b01 ;;
    optimized:3) echo 75d5824efb33cf855933fa6d54636d6108510674c001b7edf279b3196ee59ee1 ;;
    baseline:4) echo e415d29d931679084f31fa9103f076545f3ec6cb871f07f25547ce82bb2a364c ;;
    optimized:4) echo 1a24acb86cbf265686a4bdb5f1bb37a43932ddfcb275af0c4cb3a4c987f1a413 ;;
    *) exit 1 ;;
  esac
}
trial() {
  local mode=$1 n=$2 file=$3 size off call trap folded delta h expected status
  echo "$(expected "$mode" "$n")  $file" | sha256sum -c --status -
  case $mode in
    baseline) size=93; off=94208; call=617; trap=640; folded=0 ;;
    optimized) size=6; off=12288; call=537; trap=560; folded=1 ;;
  esac
  objcopy -O binary -j .text "$file" section
  for pair in "0 $size" "$call 20" "$trap 3"; do
    read -r at len <<<"$pair"
    cmp -n "$len" -i "$at:$((off+at))" section "$file"
  done
  cat >probe.s <<'ASM'
.text
.incbin "section",0,body
.org caller
# The first mode takes the original exit_group path. A second one keeps
# the original CALL and checks the returned registers and changed bytes.
entry:
.if inspect
.incbin "section",caller,5
    jmp verify
.else
.incbin "section",caller,20
.endif
.org trap
.incbin "section",trap,3
.global _start
_start:
    sub $delta,%rsp
    mov %rsp,%r12
    lea -gap(%rsp),%r15
    mov $0x123456,%ebp
    lea -160(%rsp),%rdi
    mov $160,%ecx
    mov $0xa5,%eax
    rep stosb
    jmp entry
verify:
    cmp $value,%rax
    jne broken
    cmp %r12,%rsp
    jne broken
    cmp $0x123456,%rbp
    jne broken
    lea entry+5(%rip),%rcx
    cmp %rcx,-8(%rsp)
    jne broken
    # Restore only the expected writes after checking their contents.
    movabs $0xa5a5a5a5a5a5a5a5,%rax
    mov %rax,-8(%rsp)
.if !folded
    cmpq $0x123456,-16(%rsp)
    jne broken
    cmpq $value,-40(%rsp)
    jne broken
    lea -120(%rsp),%rdx
    cmp %rdx,-48(%rsp)
    jne broken
    cmp %rdx,-56(%rsp)
    jne broken
    cmpb $value,-120(%rsp)
    jne broken
    mov %rax,-16(%rsp)
    mov %rax,-40(%rsp)
    mov %rax,-48(%rsp)
    mov %rax,-56(%rsp)
    mov %al,-120(%rsp)
.endif
    mov $20,%ecx
    lea -160(%rsp),%rdi
    repe scasq
    jne broken
    mov $value,%edi
    jmp leave
broken:
    mov $101,%edi
leave:
    mov $60,%eax
    syscall
    ud2
ASM
  for delta in 0 256; do
    for h in 0 1 2 127 128 129; do
      for inspect in 0 1; do
        if (( !folded && h < 128 && inspect )); then continue; fi
        expected=$n
        if (( !folded && h < 128 )); then expected=133; fi
        as --64 --defsym "body=$size" --defsym "caller=$call" --defsym "trap=$trap" \
          --defsym "gap=$h" --defsym "delta=$delta" --defsym "folded=$folded" \
          --defsym "value=$n" --defsym "inspect=$inspect" probe.s -o probe.o
        ld -m elf_x86_64 -z noexecstack probe.o -o probe
        status=0
        { ./probe || status=$?; } 2>diagnostic
        echo "$mode $n shift=$delta gap=$h inspect=$inspect expected=$expected got=$status"
        [[ "$status" == "$expected" ]] || { cat diagnostic >&2; exit 1; }
      done
    done
  done
}
for mode in baseline optimized; do
  trial "$mode" 3 "$1/$mode.elf"
  trial "$mode" 4 "$2/$mode.elf"
done
)
```
