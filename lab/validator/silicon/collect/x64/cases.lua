return function(case)
local ones="0xffffffffffffffff"
local dirty="0xdecafbad00000000"
local sign="0x8000000000000000"
local max="0x7fffffffffffffff"
case("nop","initial","nop")
case("ret","internal","ret")
case("call","forward","call TARGET")
case("syscall","exit_group","syscall",{rax=231,rdi=171},0,"exit")
for _,leaf in ipairs{0,1,7} do case("cpuid","leaf"..leaf,"cpuid",{rax=leaf,rcx=0},0,"cpu") end
case("xgetbv","xcr0","xgetbv",{rcx=0},0,"cpu")
for _,reg in ipairs{"rbx","rbp"} do
    case("push_reg",reg,"pushq %"..reg)
    case("pop_reg",reg,"popq %"..reg)
end
case("align_rsp_16","offset","andq $-16,%rsp")
case("sub_rsp","imm7f","subq $127,%rsp")
case("sub_rsp","imm80","subq $128,%rsp")
case("sub_rsp","zero","subq $0,%rsp")
case("mov_reg","frame","movq %rsp,%rbp")
case("mov_reg","stack","movq %rbp,%rsp")
case("mov_reg","rdi","leaq (%rax),%rdi")
case("mov_reg","r9","leaq (%rcx),%r9")
case("mov32_imm","dirty","movl $0xffffffff,%eax")
for _,r in ipairs{"rax","rcx","rdx","rsi","r8"} do
    case("mov64_imm",r,"movabsq $0x12345678aabbccdd,%"..r)
end
for _,r in ipairs{"eax","ecx"} do case("xor32_self",r,"xorl %"..r..",%"..r) end
for _,n in ipairs{"00","01","7f","80","ff"} do
    case("and32_imm","i"..n,".byte 0x83,0xe0,0x"..n,{rax=ones})
    case("cmp32_imm","i"..n,".byte 0x83,0xf8,0x"..n,{rax="0xadd00111ffffff80"})
    case("add_reg_imm","i"..n,".byte 0x48,0x83,0xc6,0x"..n,{rsi=1})
end
case("and32_imm","full","andl $0x80000000,%ecx",{rcx=ones})
case("cmp32_imm","full","cmpl $0x80000000,%ecx",{rcx=ones})
case("test32_imm","high","testl $0x80000000,%ebx",{rbx=ones})
case("test32_imm","zero","testl $0x80000000,%ebx",{rbx=dirty})
case("test32_self","zero","testl %eax,%eax",{rax=dirty})
case("test32_self","nonzero","testl %eax,%eax",{rax=ones})
for _,p in ipairs{{"zero",0,0},{"carry",ones,1},{"overflow",max,1},{"borrow",0,1},{"ones",ones,ones},{"order",sign,1}} do
    local n,a,b=unpack(p)
    case("add_reg","rcx_"..n,"addq %rcx,%rax",{rax=a,rcx=b},0)
    case("add_reg","r9_"..n,"addq %r9,%rax",{rax=a,r9=b})
    case("xor64_reg",n,"xorq %r9,%rax",{rax=a,r9=b})
    case("cmp64_reg","rsi_"..n,"cmpq %r8,%rsi",{rsi=a,r8=b})
    case("cmp64_reg","r10_"..n,"cmpq %r8,%r10",{r10=a,r8=b})
end
case("movzbl_al_edi","ones","movzbl %al,%edi",{rax=ones})
case("movzbq_self","rax","movzbq %al,%rax",{rax=ones})
case("movzbq_self","r9","movzbq %r9b,%r9",{r9=ones})
for _,r in ipairs{"rax","rcx","rdx","rsi","rdi"} do
    for _,offset in ipairs{24,160} do
        case("store_rbp_neg",r..offset,"movq %"..r..",-"..offset.."(%rbp)")
        case("load_rbp_neg",r..offset,"movq -"..offset.."(%rbp),%"..r)
    end
end
case("load_rbp_neg","r9","movq -16(%rbp),%r9")
case("lea_rbp_neg","wide","leaq -160(%rbp),%rax")
case("lea_rsi_pos","short","leaq 127(%rsi),%r10")
case("lea_rsi_pos","wrap","leaq 1(%rsi),%r10",{rsi=ones})
case("store_rip_u8","cap","movb $1,arena+65584(%rip)")
case("load_rip_u8","cap","movzbl arena+65584(%rip),%eax")
case("load_ptr_u8","byte","movzbq (%rax),%rax")
case("store_ptr_u8","byte","movb %cl,(%rax)")
case("load_buf_u8","byte","movzbq (%rdi,%rsi),%rax")
case("store_buf_u8","al","movb %al,(%rdi,%rsi)")
case("store_buf_u8","r9","movb %r9b,(%rdi,%rsi)")
case("jmp","back","jmp TARGET")
case("jmp","forward","jmp TARGET")
for _,cc in ipairs{"b","ae","e","ne","be","a"} do
    case("jcc",cc.."_back","j"..cc.." TARGET",{},0)
    case("jcc",cc.."_forward","j"..cc.." TARGET",{},65)
end
case("avx_vmovd_xmm1_r9","dirty","vmovd %r9d,%xmm1",{r9="0xfeedface89abcdef"})
case("avx_vmovd_xmm1_r9","byte","vmovd %r9d,%xmm1",{r9=13})
case("avx_vpbroadcastb","broadcast","vpbroadcastb %xmm1,%ymm1")
case("avx_vmovdqu_ld0","misaligned","vmovdqu (%rdi,%rsi),%ymm0")
for _,op in ipairs{"vpxor","vpand","vpor","vpaddb"} do
    case("avx_"..op,"all",op.." %ymm1,%ymm0,%ymm0")
end
case("avx_vmovdqu_st0","misaligned","vmovdqu %ymm0,(%rdi,%rsi)")
case("avx_vmovdqu_st1","misaligned","vmovdqu %ymm1,(%rdi,%rsi)")
case("avx_vzeroupper","dirty","vzeroupper")
end
