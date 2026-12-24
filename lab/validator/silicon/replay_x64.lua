-- Turns hardware records into AnTT checks of the x86-64 model.
-- usage: luajit replay_x64.lua RECORDS CASES X64Decode.antt OUTPUT.antt
--
-- As replay_arm64.lua does. Three kinds of record differ. `step` has a state before and after, and the
-- model has to give all of the latter. In `cpu` (cpuid and xgetbv) the processor describes itself, and
-- the model only has to agree on the bits that ask for AVX2. In `exit` the program ends.

local here = arg[0]:match("^(.*/)") or "./"
local R = dofile(here .. "records.lua")
local refuse, decimal, little, list, bool = R.refuse, R.decimal, R.little, R.list, R.bool
local records, cases, decoder, output = arg[1], arg[2], arg[3], arg[4]
assert(records and cases and decoder and output, "usage: replay_x64.lua RECORDS CASES X64Decode.antt OUTPUT.antt")

local sizes = { rip = 16, x = 16 * 16, flags = 4, ymm = 16 * 64, mem = 512 }

local function fields(r)
    local names = { "id", "form", "bytes", "win", "cpu", "os", "date", "kind" }
    for k in pairs(sizes) do
        names[#names + 1] = "pre_" .. k
        if r.kind ~= "exit" then names[#names + 1] = "post_" .. k end
    end
    if r.kind == "exit" then names[#names + 1] = "exit" end
    return names
end

local kinds = { xi_cpuid = "cpu", xi_xgetbv = "cpu", xi_syscall = "exit" }

-- The upper halves of the 16 vector registers.
local function upper(ymm)
    local out = {}
    for i = 33, #ymm, 64 do out[#out + 1] = ymm:sub(i, i + 31) end
    return table.concat(out)
end
local function is_zero(hex) return hex:match("^0*$") ~= nil end

local function check(r)
    if r.kind ~= (kinds[r.form] or "step") then refuse("Bad kind in %s", r.id) end
    if not (r.bytes:match("^%x+$") and #r.bytes % 2 == 0) then refuse("Bad bytes in %s", r.id) end
    if not R.is_hex(r.win, 16) then refuse("Bad window in %s", r.id) end
    for _, when in ipairs({ "pre_", r.kind ~= "exit" and "post_" or nil }) do
        for k, n in pairs(sizes) do
            if not R.is_hex(r[when .. k], n) then refuse("Bad %s%s in %s", when, k, r.id) end
        end
        -- Of the status flags only: overflow, sign, zero, auxiliary carry, parity and carry.
        local rest = tonumber(r[when .. "flags"], 16)
        for _, b in ipairs({ 0x800, 0x80, 0x40, 0x10, 0x4, 0x1 }) do if rest % (2 * b) >= b then rest = rest - b end end
        if rest ~= 0 then refuse("Bad %sflags in %s", when, r.id) end
    end
    if r.kind == "exit" then
        if not (r.exit:match("^%d+$") and tonumber(r.exit) < 256) then refuse("Bad exit in %s", r.id) end
        return
    end
    -- The model has ymm0 and ymm1. No instruction here may change the others, except `vzeroupper`.
    local before, after = r.pre_ymm:sub(129), r.post_ymm:sub(129)
    if r.form == "xi_avx_vzeroupper" then
        before = before:gsub(("%x"):rep(64), function(reg) return reg:sub(1, 32) .. ("0"):rep(32) end)
    end
    if before ~= after then refuse("ymm2 to ymm15 changed in %s", r.id) end
end

local forms, arity = R.forms(decoder, "X64DecInst", "xi_")
local all = R.load(records, cases, arity, fields, check)
local covered = R.coverage(all, forms, {})

local function snapshot(r, when)
    local g = function(k) return r[when .. "_" .. k] end
    local flags = tonumber(g("flags"), 16)
    local bit = function(b) return bool(math.floor(flags / b) % 2 == 1) end
    return table.concat({
        "record {",
        "    rip = " .. decimal(g("rip")) .. ";",
        "    zf = " .. bit(0x40) .. "; cf = " .. bit(1) .. ";",
        "    x = " .. list(g("x"), 16, decimal) .. ";",
        "    ymm0 = " .. little(g("ymm"):sub(1, 64)) .. ";",
        "    ymm1 = " .. little(g("ymm"):sub(65, 128)) .. ";",
        "    clean = " .. bool(is_zero(upper(g("ymm")))) .. ";",
        "    mem = " .. little(g("mem")) .. ";",
        "  }",
    }, "\n")
end

local out = {}
for _, r in ipairs(all) do
    local name = "silicon_x64_" .. r.id
    local call = table.concat({
        list(r.bytes, 2, decimal), R.position(forms, r.form), decimal(r.win), "\n  (" .. snapshot(r, "pre") .. ")",
    }, " ")
    local claim
    if r.kind == "exit" then
        claim = "exits_like_silicon " .. call .. " " .. r.exit
    else
        claim = (r.kind == "cpu" and "asks_like_silicon " or "steps_like_silicon ") .. call .. "\n  (" .. snapshot(r, "post") .. ")"
    end
    out[#out + 1] = "pub " .. name .. " : " .. claim .. " ≡ true\n" .. name .. " = refl\n"
end
R.write(here .. "SiliconX64.template.antt", output, {
    ["@FORMS@"] = table.concat(forms, ", "),
    ["@FORM_NUMBER@"] = R.form_numbers(forms, arity, "X64DecInst"),
    ["@CASES@"] = table.concat(out, "\n"),
})
print(#all .. " records of " .. covered .. " of " .. #forms .. " forms")
