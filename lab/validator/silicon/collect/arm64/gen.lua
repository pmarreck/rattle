-- Generates assembler and C declarations. No input from the model or from its output records.
local dir = assert(arg[1], "usage: luajit gen.lua OUTPUT_DIR")
local source = arg[0]:match("^(.*/)") or "./"
local asm = assert(io.open(dir .. "/cases.s","w"))
local h = assert(io.open(dir .. "/cases.inc","w"))
local function emit(...)
    assert(asm:write(table.concat({...},"\n"),"\n"))
end
local function ins(fmt,...) emit(string.format(fmt,...)) end

-- Stack: memory window at +0, snapshots at +512 and +1728, caller saves at +3072.
-- x27 points at the active snapshot. No test changes x27. x18 stays reserved.
local function snapshot(post,sm,pc)
    local shift = post and 1216 or 0
    ins("str x27,[x27,#%d]",shift+216)
    ins("str x16,[x27,#%d]",shift+128)
    if post then emit("add x27,x27,#1216") end
    for i = 0,30 do
        if i~=16 and i~=27 then ins("str x%d,[x27,#%d]",i,8*i) end
    end
    emit("mov x16,sp","str x16,[x27,#248]","adr x16,"..pc,"str x16,[x27,#256]")
    for i,r in ipairs({"nzcv","fpcr","fpsr","SVCR"}) do
        emit("mrs x16,"..r)
        ins("str x16,[x27,#%d]",256+8*i)
    end
    emit("rdsvl x16,#1","str x16,[x27,#296]")
    if sm then
        -- At SVL 64 the low 16 bytes are the V view. Each following store covers
        -- the unwanted upper bytes. Save full Z0 and Z1 last in distinct slots.
        for i=0,33 do
            ins("add x16,x27,#%d",i<32 and 304+16*i or 816+64*(i-32))
            ins("str z%d,[x16]",i%32)
        end
        emit("add x16,x27,#944","str p0,[x16]")
    else
        for i=0,31 do ins("str q%d,[x27,#%d]",i,304+16*i) end
    end
    ins("sub x16,x27,#%d",512+shift)
    for n=0,248,8 do
        ins("ldr x17,[x16,#%d]",n)
        ins("str x17,[x27,#%d]",960+n)
    end
    if not post then emit("ldr x16,[x27,#128]","ldr x17,[x27,#136]") end
end

local cases,ids={},{}
emit(".text",".arch armv9-a+sme2")
for row in io.lines(source.."cases.txt") do
    local form,name,a,b,flags,p,pre,post,op=row:match(
        "^([%w_]+) ([%w_]+) ([%dxabcdef]+) ([%dxabcdef]+) (%d+) ([%dxabcdef]+) ([01]) ([01]) (.+)$")
    assert(op,row)
    local id=form.."_"..name
    assert(not ids[id],id)
    ids[id]=true
    local f="test_"..#cases
    local pc,hit,nextpc="Lins_"..f,"Lhit_"..f,"Lnext_"..f
    local branch=op:find("TARGET") or form=="ret"
    op=op:gsub("TARGET",hit)
    h:write("extern void ",f,"(State*,const State*);\n")
    cases[#cases+1]=string.format('{"%s","%s",%s,%sULL,%sULL,%s,%sULL}',id,form,f,a,b,flags,p)
    emit(".p2align 2",".globl _"..f,"_"..f..":","sub sp,sp,#1,lsl #12","add x16,sp,#3072")
    for i=19,29,2 do ins("stp x%d,x%d,[x16,#%d]",i,i+1,(i-19)*8) end
    for i=8,14,2 do ins("stp d%d,d%d,[x16,#%d]",i,i+1,96+(i-8)*8) end
    emit("str x0,[x16,#160]","mov x16,x1","add x27,sp,#512")
    for n=0,248,8 do
        ins("ldr x17,[x16,#%d]",960+n)
        ins("str x17,[sp,#%d]",n)
    end
    if pre=="1" then
        emit("smstart sm")
        for i=0,31 do
            ins("add x17,x16,#%d",i<2 and 816+64*i or 304+16*i)
            ins("ldr z%d,[x17]",i)
        end
        emit("add x17,x16,#944","ldr p0,[x17]")
    else
        for i=0,31 do ins("ldr q%d,[x16,#%d]",i,304+16*i) end
    end
    emit("ldr x17,[x16,#264]","msr nzcv,x17")
    for i=0,30 do
        if i~=9 and i~=16 and i~=18 and i~=27 then ins("ldr x%d,[x16,#%d]",i,8*i) end
    end
    emit("ldr x16,[x16,#128]","add x9,sp,#80","add sp,sp,#64")
    if form=="ret" then emit("adr x30,"..hit) end
    snapshot(false,pre=="1",pc)
    -- Separate landing labels let the processor choose which PC to report.
    if branch and name:find("back") then emit("b "..pc,hit..":","b Lcapture_"..f) end
    emit(pc..":",op,nextpc..":")
    if branch then
        emit("b Lfall_"..f)
        if not name:find("back") then emit(hit..":") end
        emit("Lcapture_"..f..":")
        snapshot(true,post=="1",hit)
        emit("b Lfinish_"..f,"Lfall_"..f..":")
    end
    snapshot(true,post=="1",nextpc)
    emit("Lfinish_"..f..":")
    if post=="1" then emit("smstop sm") end
    emit("sub x16,x27,#1728","mov sp,x16","add x16,sp,#3072","ldr x0,[x16,#160]",
         "add x1,sp,#512","mov x2,#2432","bl _memcpy","add x16,sp,#3072")
    for i=8,14,2 do ins("ldp d%d,d%d,[x16,#%d]",i,i+1,96+(i-8)*8) end
    for i=19,29,2 do ins("ldp x%d,x%d,[x16,#%d]",i,i+1,(i-19)*8) end
    emit("add sp,sp,#1,lsl #12","ret")
end
h:write("static const Case cases[]={\n",table.concat(cases,",\n"),"\n};\n")
assert(h:close())
assert(asm:close())
