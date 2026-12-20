// Same entry address under both C symbol conventions.
.text
.p2align 2
.globl _xor_neon
.globl xor_neon
_xor_neon:
xor_neon:
    ldr q0, [x0]
    ldr q1, [x1]
    eor v0.16b, v0.16b, v1.16b
    str q0, [x2]
    ret
