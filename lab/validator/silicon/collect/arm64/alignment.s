.text
.globl _aligned,_via_x9,_via_sp
.macro setup
sub sp,sp,#32
str xzr,[sp,#8]
add x9,sp,#8
.endm
_aligned:
setup
ldr x0,[sp,#8]
add sp,sp,#32
ret
_via_x9:
setup
add sp,sp,#8
ldr x0,[x9]
add sp,sp,#24
ret
_via_sp:
setup
add sp,sp,#8
ldr x0,[sp]
add sp,sp,#24
ret
