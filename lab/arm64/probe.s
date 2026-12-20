// Test-only wrapper. X1 points to the three SP samples and caller FP. scalar_entry
// leaves X1 untouched and writes X10 on each visit to flip.
.text
.p2align 2
.globl scalar_probe
.globl _scalar_probe
scalar_probe:
_scalar_probe:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov x10, sp
    str x10, [x1]
    bl _scalar_entry
    mov x9, sp
    stp x10, x9, [x1, #8]
    str x29, [x1, #24]
    ldp x29, x30, [sp], #16
    ret
