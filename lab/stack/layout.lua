-- SPDX-License-Identifier: AGPL-3.0-only
-- Adapted from opus-rattle's comparison. Generate the model inputs for
-- this one straight-line example. Refuse instructions we don't recognize.
local names = {"main", "middle", "few", "many"}
local id, bodies = {}, {}
for i, name in ipairs(names) do id[name] = i - 1 end
local lines = io.lines(arg[1])
local function take()
    return assert(lines(), "truncated function")
end
local function expect(want)
    local found = take()
    assert(found == want, "expected " .. want .. ", found " .. found)
end

-- The body only moves words and does register arithmetic. No register
-- listed here can change the frame pointer, stack pointer or stack limit.
local regs = {rax=true, eax=true, rdi=true, edi=true, rsi=true, esi=true,
              rdx=true, edx=true, rcx=true, ecx=true}
local function ordinary(line, fixed)
    local op, dst, src = line:match("^(%a+) ([^,]+),([^,]+)$")
    if not (op == "mov" or op == "xor" or op == "or" or op == "and") then return false end
    local function slot(operand)
        local offset = operand:match("^QWORD PTR %[rbp%-0x(%x+)%]$")
        local n = offset and tonumber(offset, 16)
        return n and n >= 8 and n <= fixed
    end
    return (regs[dst] and (regs[src] or slot(src) or src:match("^0x%x+$")))
        or (op == "mov" and slot(dst) and regs[src])
end

local function body()
    expect("mov QWORD PTR [rsp-0x8],rbp")
    expect("lea rbp,[rsp-0x8]")
    local offset = assert(take():match("^lea rax,%[rbp%-0x(%x+)%]$"), "unknown fixed storage")
    local fixed = tonumber(offset, 16)
    expect("cmp rax,r15")
    expect("jl <_overflow>")
    expect("mov rsp,rax")
    local calls, peak, extra = {}, fixed + 16, 0
    while true do
        local line = take()
        local down = line:match("^lea rsp,%[rsp%-0x(%x+)%]$")
        local up = line:match("^lea rsp,%[rsp%+0x(%x+)%]$")
        local callee = line:match("^call <chain::(%w+)>$")
        if line == "lea rsp,[rbp+0x8]" then
            assert(extra == 0, "unbalanced call area")
            expect("mov rbp,QWORD PTR [rbp+0x0]")
            expect("ret")
            return {calls=calls, peak=peak}
        elseif down then
            assert(extra == 0, "nested call area")
            extra = tonumber(down, 16)
            peak = math.max(peak, fixed + 16 + extra)
            expect("cmp rsp,r15")
            expect("jl <_overflow>")
        elseif up then
            assert(extra == tonumber(up, 16), "wrong call area release")
            extra = 0
        elseif callee then
            assert(id[callee], "unknown target " .. callee)
            calls[#calls + 1] = {name=callee, depth=fixed + 16 + extra}
        else
            assert(ordinary(line, fixed), "unsupported instruction or slot: " .. line)
        end
    end
end

for label in lines do
    local name = label:match("^<chain::(%w+)>:$")
    assert(id[name] and not bodies[name], "unexpected label " .. label)
    bodies[name] = body()
end
print("pub data Edge : ℕ → ℕ → ℕ → Type 0 where")
for i, name in ipairs(names) do
    local fn = assert(bodies[name], "missing " .. name)
    for _, call in ipairs(fn.calls) do
        print(("  %s : Edge %d %d %d"):format(call.name, i - 1, id[call.name], call.depth))
    end
end
print()
print("abbrev peak : ℕ → ℕ")
local patterns = {"zero", "(suc zero)", "(suc (suc zero))", "(suc (suc (suc _)))"}
for i, name in ipairs(names) do
    print(("peak %s = %d"):format(patterns[i], bodies[name].peak))
end
