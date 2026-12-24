-- Turns hardware records into AnTT checks of the ARM64 model.
-- usage: luajit replay_arm64.lua RECORDS CASES A64Decode.antt OUTPUT.antt
--
-- Each record is one instruction that ran alone on a real processor, with the state before and after
-- it. The generated module decodes the same word, runs one step of the model from the state before,
-- and compares the result with the state after. A form that the decoder accepts and that has no
-- record is an error, unless it is listed in `missing` with a reason.

local here = arg[0]:match("^(.*/)") or "./"
local R = dofile(here .. "records.lua")
local refuse, decimal, little, list, bool = R.refuse, R.decimal, R.little, R.list, R.bool
local records, cases, decoder, output = arg[1], arg[2], arg[3], arg[4]
assert(records and cases and decoder and output, "usage: replay_arm64.lua RECORDS CASES A64Decode.antt OUTPUT.antt")

local missing = {
    di_svc0 = "the model knows it only as Linux's exit_group, and macOS has another convention",
}

-- Every field of a state, with its number of hexadecimal digits.
local sizes = {
    pc = 16, sp = 16, nzcv = 1, x = 31 * 16, v = 32 * 32, sm = 1, mem = 512, fpcr = 8, fpsr = 8, svcr = 1,
}
local stream_sizes = { z0 = 128, z1 = 128, p0 = 16 }
local names = { "id", "form", "word", "win", "svl", "cpu", "os", "date" }
for _, when in ipairs({ "pre_", "post_" }) do
    for k in pairs(sizes) do names[#names + 1] = when .. k end
    for k in pairs(stream_sizes) do names[#names + 1] = when .. k end
end

local function check(r)
    if not R.is_hex(r.word, 8) then refuse("Bad word in %s", r.id) end
    if not R.is_hex(r.win, 16) then refuse("Bad window in %s", r.id) end
    if r.svl ~= "64" then refuse("Vector length %s in %s", r.svl, r.id) end
    for _, when in ipairs({ "pre_", "post_" }) do
        for k, n in pairs(sizes) do
            if not R.is_hex(r[when .. k], n) then refuse("Bad %s%s in %s", when, k, r.id) end
        end
        local sm = r[when .. "sm"]
        if sm ~= "0" and sm ~= "1" then refuse("Bad %ssm in %s", when, r.id) end
        -- Bit 0 of SVCR is the streaming mode, and bit 1 is the ZA array, which nothing here turns on.
        if r[when .. "svcr"] ~= sm then refuse("%ssm and %ssvcr differ in %s", when, when, r.id) end
        for k, n in pairs(stream_sizes) do
            local v = r[when .. k]
            if not (sm == "1" and R.is_hex(v, n) or sm == "0" and v == "-") then refuse("Bad %s%s in %s", when, k, r.id) end
        end
        -- v0 and v1 are the first 16 bytes of z0 and z1.
        if sm == "1" and r[when .. "v"]:sub(1, 64) ~= r[when .. "z0"]:sub(1, 32) .. r[when .. "z1"]:sub(1, 32) then
            refuse("%sv and %sz0 or %sz1 differ in %s", when, when, when, r.id)
        end
    end
end

local forms, arity = R.forms(decoder, "A64DecInst", "di_")
local all = R.load(records, cases, arity, function() return names end, check)
local covered = R.coverage(all, forms, missing)

local function snapshot(r, when)
    local g = function(k) return r[when .. "_" .. k] end
    local on = g("sm") == "1"
    local f = tonumber(g("nzcv"), 16)
    local bit = function(b) return bool(math.floor(f / b) % 2 == 1) end
    return table.concat({
        "record {",
        "    pc = " .. decimal(g("pc")) .. ";",
        "    sp = " .. decimal(g("sp")) .. ";",
        "    n = " .. bit(8) .. "; z = " .. bit(4) .. "; c = " .. bit(2) .. "; o = " .. bit(1) .. ";",
        "    x = " .. list(g("x"), 16, decimal) .. ";",
        "    v = " .. list(g("v"), 32, little) .. ";",
        "    sm = " .. bool(on) .. ";",
        "    z0 = " .. (on and little(g("z0")) or "0") .. ";",
        "    z1 = " .. (on and little(g("z1")) or "0") .. ";",
        "    p0 = " .. (on and little(g("p0")) or "0") .. ";",
        "    mem = " .. little(g("mem")) .. ";",
        "  }",
    }, "\n")
end

local out = {}
for _, r in ipairs(all) do
    local name = "silicon_" .. r.id
    out[#out + 1] = table.concat({
        "pub " .. name .. " : agrees_with_silicon " .. decimal(r.word) .. " " .. R.position(forms, r.form)
            .. " " .. decimal(r.win) .. " " .. r.svl,
        "  (" .. snapshot(r, "pre") .. ")",
        "  (" .. snapshot(r, "post") .. ") ≡ true",
        "unfolding xor",
        name .. " = refl",
        "",
    }, "\n")
end
R.write(here .. "SiliconArm64.template.antt", output, {
    ["@FORMS@"] = table.concat(forms, ", "),
    ["@FORM_NUMBER@"] = R.form_numbers(forms, arity, "A64DecInst"),
    ["@CASES@"] = table.concat(out, "\n"),
})
print(#all .. " records of " .. covered .. " of " .. #forms .. " forms")
