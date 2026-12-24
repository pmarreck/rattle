-- Binary byte-patcher for `lab/validator/check` negative controls.
-- Parses a named `Bytes` list literal (`name = [ ... ]`) in a `.antt` file and
-- applies an exact byte/word mutation at a specified 0-based file offset, verifying
-- the original expected byte/word before patching so no mutation can ever silently miss.

local path, symbol, mode, offset_s, expect_s, patch_s =
    arg[1], arg[2], arg[3], arg[4], arg[5], arg[6]
assert(path and symbol and mode and offset_s and expect_s and patch_s, "usage: mutate.lua FILE SYMBOL MODE OFF EXPECT PATCH")

local f = assert(io.open(path, "r"))
local src = assert(f:read("*a"))
f:close()

local pat = "(" .. symbol .. "%s*=%s*%[)([^%]]*)(%])"
local pre, body, post = src:match(pat)
assert(pre and body and post, "symbol not found: " .. symbol)

local bytes = {}
for num in body:gmatch("%d+") do
    bytes[#bytes + 1] = tonumber(num)
end

local off = tonumber(offset_s)
assert(off and off >= 0, "bad offset: " .. tostring(offset_s))

if mode == "byte" then
    local idx = off + 1
    local exp = tonumber(expect_s)
    local rep = tonumber(patch_s)
    assert(bytes[idx] == exp, string.format("byte mismatch at 0x%x: got %s expected %s", off, tostring(bytes[idx]), tostring(exp)))
    bytes[idx] = rep
elseif mode == "u32" then
    local exp = tonumber(expect_s)
    local rep = tonumber(patch_s)
    local got = bytes[off + 1] + 256 * (bytes[off + 2] + 256 * (bytes[off + 3] + 256 * bytes[off + 4]))
    assert(got == exp, string.format("u32 mismatch at 0x%x: got 0x%08x expected 0x%08x", off, got, exp))
    bytes[off + 1] = rep % 256
    bytes[off + 2] = math.floor(rep / 256) % 256
    bytes[off + 3] = math.floor(rep / 65536) % 256
    bytes[off + 4] = math.floor(rep / 16777216) % 256
elseif mode == "copy" then
    -- Inserts at OFF a copy of PATCH bytes that begin at EXPECT
    local from, count = tonumber(expect_s), tonumber(patch_s)
    assert(off <= #bytes and from + count <= #bytes, "copy out of range")
    local copied = {}
    for i = 1, count do copied[i] = bytes[from + i] end
    for i = 1, count do table.insert(bytes, off + i, copied[i]) end
else
    error("unknown mode: " .. tostring(mode))
end

local lines = {}
for i = 1, #bytes, 20 do
    local chunk = {}
    for j = i, math.min(i + 19, #bytes) do
        chunk[#chunk + 1] = tostring(bytes[j])
    end
    lines[#lines + 1] = "  " .. table.concat(chunk, ", ")
end
local new_body = "\n" .. table.concat(lines, ",\n") .. "\n"

local s_start, s_end = src:find(pat)
local updated = src:sub(1, s_start - 1) .. pre .. new_body .. post .. src:sub(s_end + 1)
local out = assert(io.open(path, "w"))
out:write(updated)
out:close()
