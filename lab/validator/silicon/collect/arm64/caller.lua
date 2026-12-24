-- Wrap the 320 captured instruction words at their original page offsets.
local dir = assert(arg[1])
local f = assert(io.open(assert(arg[2])))
local src = f:read("*a")
f:close()
local bytes = {}
for b in assert(src:match("c77_macho_p1%s*=%s*%[([^%]]+)%]")):gmatch("%d+") do
    bytes[#bytes+1] = string.char(tonumber(b))
end
local chunk = table.concat(bytes)
local function u32(s,off)
    local a,b,c,d = s:byte(off+1,off+4)
    return a+256*(b+256*(c+256*d))
end
local function le(v)
    local s = ""
    for i=1,4 do s=s..string.char(v%256); v=math.floor(v/256) end
    return s
end
local entry=0x4a8
local text=chunk:sub(entry+1,entry+1280)
assert(u32(chunk,0x410)==entry and #text==1280,"unexpected entry or length")
local asm = assert(io.open(dir.."/caller.s","w"))
local h = assert(io.open(dir.."/caller.inc","w"))
local function emit(...) asm:write(table.concat({...},"\n"),"\n") end
local function ins(fmt,...) emit(string.format(fmt,...)) end
local cases={}
emit(".text",".arch armv9-a+sme2")
local function run(id,cap,expected,...)
    local name="c77_"..id
    local change={...}
    local t=text
    for i=1,#change,3 do
        local off=change[i]-entry
        assert(off>=0 and off+4<=#t and u32(t,off)==change[i+1],id)
        t=t:sub(1,off)..le(change[i+2])..t:sub(off+5)
    end
    emit(".p2align 12",".space 0x4a8",".globl _body_"..name,"_body_"..name..":")
    for i=0,1276,4 do ins(".inst 0x%08x",u32(t,i)) end
    -- The cold external call is unreachable given the warm word. Trap if reached.
    emit("brk #0",".space 0x8000-0x9ac",".long "..cap)
    h:write("extern void ",name,"(void); extern const unsigned char body_",name,"[];\n")
    local ns={}
    for i=1,#t do ns[i]=t:byte(i) end
    h:write("static const unsigned char expected_",name,"[1280]={",table.concat(ns,","),"};\n")
    cases[#cases+1]=string.format('{"%s",%d,%s,body_%s,expected_%s,%d}',id,cap,name,name,name,expected)
    emit(".globl _"..name,"_"..name..":","sub sp,sp,#160")
    for i=19,29,2 do ins("stp x%d,x%d,[sp,#%d]",i,i+1,(i-19)*8) end
    for i=8,14,2 do ins("stp d%d,d%d,[sp,#%d]",i,i+1,96+(i-8)*8) end
    emit("adrp x9,_observed@PAGE","add x9,x9,_observed@PAGEOFF","mov x10,sp","str x10,[x9,#152]")
    for i=19,29 do ins("ldr x%d,[x9,#%d]",i,(i-19)*8) end
    for i=8,15 do ins("ldr d%d,[x9,#%d]",i,88+(i-8)*8) end
    emit("bl _body_"..name,"adrp x9,_observed@PAGE","add x9,x9,_observed@PAGEOFF","mov x10,sp",
         "str x10,[x9,#312]","str x0,[x9,#320]","mrs x10,SVCR","str x10,[x9,#328]",
         "ldr x10,[x9,#152]","mov sp,x10")
    for i=19,29 do ins("str x%d,[x9,#%d]",i,160+(i-19)*8) end
    for i=8,15 do ins("str d%d,[x9,#%d]",i,248+(i-8)*8) end
    for i=8,14,2 do ins("ldp d%d,d%d,[sp,#%d]",i,i+1,96+(i-8)*8) end
    for i=19,29,2 do ins("ldp x%d,x%d,[sp,#%d]",i,i+1,(i-19)*8) end
    emit("add sp,sp,#160","ret")
end
run("original",1,0)
run("neon",0,0)
run("restore14",1,3*2^17,0x5fc,0x6d433fee,0x6d412fea)
run("restore12",1,3*2^15,0x600,0x6d4237ec,0x6d433fee)
run("restore10",1,3*2^13,0x604,0x6d412fea,0x6d4237ec)
run("restore8",1,3*2^11,0x608,0x6cc427e8,0x910103ff)
run("reorder",1,0,0x5fc,0x6d433fee,0x6d412fea,0x604,0x6d412fea,0x6d433fee)
run("later",1,3*2^17,0x6ec,0x6d433fee,0x6d4237ec)
run("first",1,3*2^17,0x8d0,0x6d433fee,0x6d4237ec)
run("sp",1,2^19,0x4c4,0xa8c27bfd,0xa8c37bfd)
run("x19",1,1,0x4c0,0x92401c00,0xaa0003f3)
run("x28",1,2^9,0x4c0,0x92401c00,0xaa0003fc)
h:write("static const Test tests[]={\n",table.concat(cases,",\n"),"\n};\n")
assert(h:close())
assert(asm:close())
