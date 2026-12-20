// Hand assembly for the scalar fixture. X0 is the unsigned byte budget.
// Reserve W0 = 256 for failure, outside the range of any u8 result.
.text
.p2align 2
.globl scalar_entry
.globl _scalar_entry
scalar_entry:
_scalar_entry:
    cmp x0, #32
    b.lo 1f
// main
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov w0, #42
    bl 2f
    ldp x29, x30, [sp], #16
    ret
1:
    mov w0, #256
    ret
2: // twice
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl 3f
    bl 3f
    ldp x29, x30, [sp], #16
    ret
3: // flip
    mov x10, sp
    eor w0, w0, #1
    ret
