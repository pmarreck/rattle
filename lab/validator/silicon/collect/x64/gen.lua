-- Generate one callable observer per instruction. Use the system assembler for branch distances.
local dir=assert(arg[1])
local f=assert(io.open(dir.."/measure.s","w"))
local h=assert(io.open(dir.."/cases.inc","w"))
local function out(...) f:write(table.concat({...},"\n"),"\n") end
local function ins(fmt,...) out(fmt:format(...)) end
local regs={"rax","rcx","rdx","rbx","rsp","rbp","rsi","rdi","r8","r9","r10","r11","r12","r13","r14","r15"}
local idx={}
for i,r in ipairs(regs) do idx[r]=i-1 end
local cases,ids={},{}
out(".text")
local function snap(dest,pc)
    for i,r in ipairs(regs) do ins("movq %%%s,%s+%d(%%rip)",r,dest,(i-1)*8) end
    -- Use the host stack for PUSHFQ, outside the observed memory window.
    out("movq host_rsp(%rip),%rsp","pushfq","popq "..dest.."+136(%rip)",
        "leaq "..pc.."(%rip),%rax","movq %rax,"..dest.."+128(%rip)")
    for i=0,15 do ins("vmovdqu %%ymm%d,%s+%d(%%rip)",i,dest,144+i*32) end
    for i=0,248,8 do
        ins("movq arena+%d(%%rip),%%rax",65536+i)
        ins("movq %%rax,%s+%d(%%rip)",dest,656+i)
    end
    out("movq "..dest.."(%rip),%rax","movq "..dest.."+32(%rip),%rsp")
end
local function one(form,name,op,values,flags,kind)
    local id=form.."_"..name
    assert(not ids[id],id)
    ids[id]=true
    local fn="measure_"..#cases
    local pc,after,target=fn.."_pc",fn.."_next",fn.."_hit"
    local branch=op:find("TARGET")
    op=op:gsub("TARGET",target)
    kind=kind or "step"
    h:write("extern void ",fn,"(void); extern const unsigned char ",pc,"[],",after,"[];\n")
    local list={}
    for _,r in ipairs(regs) do
        local v=values and values[r]
        if v then list[#list+1]="{"..idx[r]..","..v.."ULL}" end
    end
    list[#list+1]="{-1,0}"
    cases[#cases+1]=string.format('{"%s","xi_%s","%s",%s,%s,%s,%d,{%s}}',id,form,kind,fn,pc,after,flags or 0x8d5,table.concat(list,","))
    out(".p2align 4",".globl "..fn..","..pc..","..after,fn..":",
        "push %rbx","push %rbp","push %r12","push %r13","push %r14","push %r15",
        "movq %rsp,host_rsp(%rip)","pushq seed+136(%rip)","popfq")
    for i=0,15 do ins("vmovdqu seed+%d(%%rip),%%ymm%d",144+i*32,i) end
    for i,r in ipairs(regs) do ins("movq seed+%d(%%rip),%%%s",(i-1)*8,r) end
    if form=="ret" or form=="syscall" then out("vzeroupper") end
    if form=="ret" then out("call "..fn.."_setup",target..":","jmp "..fn.."_done",fn.."_setup:") end
    snap("before",pc)
    if kind=="exit" then
        out("leaq before(%rip),%rsi","movq shared(%rip),%rdi","movq $114,%rcx","rep movsq",
            "movq before+8(%rip),%rcx","movq before+48(%rip),%rsi","movq before+56(%rip),%rdi")
    end
    local back=branch and name:find("back")
    if back then out("jmp "..pc,target..":","jmp "..fn.."_taken") end
    out(pc..":",op,after..":")
    if kind=="exit" then out("ud2")
    elseif form=="ret" then
        out("ud2",fn.."_done:")
        snap("result",target)
    elseif form=="call" then
        out("jmp "..fn.."_finish",target..":")
        snap("result",target)
        out("ret")
    elseif branch then
        out("jmp "..fn.."_fall")
        if not back then out(target..":") end
        out(fn.."_taken:")
        snap("result",target)
        out("jmp "..fn.."_finish",fn.."_fall:")
        snap("result",after)
    else snap("result",after) end
    out(fn.."_finish:","movq host_rsp(%rip),%rsp","vzeroupper",
        "pop %r15","pop %r14","pop %r13","pop %r12","pop %rbp","pop %rbx","ret")
end
assert(loadfile((arg[0]:match("^(.*/)") or "./").."cases.lua"))()(one)
out('.section .note.GNU-stack,"",@progbits')
h:write("static const Test cases[]={\n",table.concat(cases,",\n"),"\n};\n")
assert(h:close());assert(f:close())
