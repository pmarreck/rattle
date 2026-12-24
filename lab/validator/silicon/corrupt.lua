-- Changes one recorded value, to show that the replay compares it.
-- usage: luajit corrupt.lua RECORDS ID FIELD OFFSET BIT OUTPUT   flips BIT (1, 2, 4 or 8) of the
--                                                            hexadecimal digit at OFFSET
--        luajit corrupt.lua RECORDS --without FORM OUTPUT      leaves out every record of a form
local records = arg[1]
local f = assert(io.open(records))
local text = f:read("*a")
f:close()
local out, changed = {}, 0
local drop = arg[2] == "--without"
for line in text:gmatch("[^\n]+") do
    if drop then
        if line:find(" form=" .. arg[3] .. " ", 1, true) then changed = changed + 1 else out[#out + 1] = line end
    else
        local id, field, offset, bit = arg[2], arg[3], tonumber(arg[4]), tonumber(arg[5])
        if line:sub(1, #id + 4) == "id=" .. id .. " " then
            local a, b = line:find(" " .. field .. "=%x+")
            assert(a, "no such field")
            local at = a + #field + 2 + offset
            assert(at <= b, "offset past the field")
            local old = tonumber(line:sub(at, at), 16)
            local digit = string.format("%x", old % (2 * bit) >= bit and old - bit or old + bit)
            line = line:sub(1, at - 1) .. digit .. line:sub(at + 1)
            changed = changed + 1
        end
        out[#out + 1] = line
    end
end
assert(changed > 0, "nothing changed")
f = assert(io.open(drop and arg[4] or arg[6], "w"))
f:write(table.concat(out, "\n"), "\n")
f:close()
