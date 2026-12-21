// Test-only probe wrappers. Fill 32 bytes below SP with 0xa5 before
// invoking storage_entry / storage_changed, record incoming/outgoing SP
// in samples[0..1], and copy those 32 bytes into snap[0..31].
// Never touches platform-reserved x18.
.text
.p2align 2
.globl storage_probe
.globl _storage_probe
storage_probe:
_storage_probe:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    stp x19, x20, [sp, #-16]!
    mov x19, x2
    mov x20, x3
    mov x9, #0xa5a5
    movk x9, #0xa5a5, lsl #16
    movk x9, #0xa5a5, lsl #32
    movk x9, #0xa5a5, lsl #48
    stp x9, x9, [sp, #-32]
    stp x9, x9, [sp, #-16]
    mov x10, sp
    str x10, [x19]
    bl _storage_entry
    mov x10, sp
    str x10, [x19, #8]
    ldp x11, x12, [sp, #-32]
    stp x11, x12, [x20]
    ldp x11, x12, [sp, #-16]
    stp x11, x12, [x20, #16]
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

.globl storage_probe_changed
.globl _storage_probe_changed
storage_probe_changed:
_storage_probe_changed:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    stp x19, x20, [sp, #-16]!
    mov x19, x2
    mov x20, x3
    mov x9, #0xa5a5
    movk x9, #0xa5a5, lsl #16
    movk x9, #0xa5a5, lsl #32
    movk x9, #0xa5a5, lsl #48
    stp x9, x9, [sp, #-32]
    stp x9, x9, [sp, #-16]
    mov x10, sp
    str x10, [x19]
    bl _storage_changed
    mov x10, sp
    str x10, [x19, #8]
    ldp x11, x12, [sp, #-32]
    stp x11, x12, [x20]
    ldp x11, x12, [sp, #-16]
    stp x11, x12, [x20, #16]
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret
