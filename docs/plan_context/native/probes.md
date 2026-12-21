# The same source gave different stack cutoffs on amd64

For [the live byte](storage.md), **the baseline takes its overflow trap at a
127-byte gap and returns at 128. The folded body returns even at zero.**
These are measured function calls with synthetic callers on amd64 Linux,
2026-12-21. A gap is pre-CALL RSP minus R15. Both callers have real backing
for all writes. Neither passes a logical quota. A native guard cannot by
itself implement the [two-site MIR rule](storage.md).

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

Use the Bash procedure in [recovery](IMPLEMENTATION.md#0-recover-the-exact-input)
through both builds, keeping its variables in the same shell. Use an
amd64 Linux host with GNU binutils. This additional diagnostic is separate
from the acceptance suite. Run the following in a subshell at repository
root. Only the freshly created directory is used for outputs.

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
