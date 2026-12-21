// Hand assembly for the live-byte storage fixture (storage.rt, *p = 3 and *p = 4).
// X0 = unsigned logical quota Q, X1 = unsigned physical stack gap.
// W0 returns:
//   256 -> Q = 0 (logical refusal at frame entry, cursor 0, 0 stack writes)
//   257 -> Q = 1 (logical refusal at storage allocation, cursor 1, 0 stack writes)
//   258 -> Q >= 2 and gap < 16 (physical backing refusal, 0 stack writes)
//   3 / 4 -> Q >= 2 and gap >= 16 (reloaded live byte after alias store)
// Never touches platform-reserved x18 or callee-saved x19..x30.
.text
.p2align 2
.globl storage_entry
.globl _storage_entry
storage_entry:
_storage_entry:
    cmp x0, #1
    b.lo 1f
    cmp x0, #2
    b.lo 2f
    cmp x1, #16
    b.lo 3f
    sub sp, sp, #16
    mov x2, sp
    mov w4, #2
    strb w4, [x2]
    mov x3, x2
    mov w4, #3
    strb w4, [x3]
    ldrb w0, [x2]
    add sp, sp, #16
    ret
1:
    mov w0, #256
    ret
2:
    mov w0, #257
    ret
3:
    mov w0, #258
    ret

.globl storage_changed
.globl _storage_changed
storage_changed:
_storage_changed:
    cmp x0, #1
    b.lo 4f
    cmp x0, #2
    b.lo 5f
    cmp x1, #16
    b.lo 6f
    sub sp, sp, #16
    mov x2, sp
    mov w4, #2
    strb w4, [x2]
    mov x3, x2
    mov w4, #4
    strb w4, [x3]
    ldrb w0, [x2]
    add sp, sp, #16
    ret
4:
    mov w0, #256
    ret
5:
    mov w0, #257
    ret
6:
    mov w0, #258
    ret
