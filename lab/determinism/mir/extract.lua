-- The test corpus has exactly two crates. Walk the named records, never
-- search for symbols inside packed bodies or optimizer hints. Keep 64-bit
-- item IDs as bytes so no bits are lost through Lua numbers.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = assert(f:read("*a"))
    assert(f:close())
    return s
end

local fixture = arg[3] or "shared"
local expected = assert(({ shared = 3, storage = 1, control = 1 })[fixture], "unknown fixture")
local function project(data)
    local pos = 1
    local function take(n)
        assert(n <= #data + 1 - pos, "truncated record")
        pos = pos + n
        return data:sub(pos - n, pos - 1)
    end
    local function u32()
        local a, b, c, d = take(4):byte(1, 4)
        return a + 256 * (b + 256 * (c + 256 * d))
    end
    local function count()
        local n = take(1):byte()
        if n ~= 255 then return n end
        n = u32()
        assert(n >= 255, "noncanonical length")
        return n
    end
    local function named()
        local id = take(8)
        take(count())
        take(u32())
        return id
    end

    take(12)
    assert(count() == 2, "unexpected crate count")
    local ids = {}
    local core = count()
    for _ = 1, core do ids[named()] = true end
    local declarations = count()
    for _ = 1, declarations do named() end
    local start = pos
    assert(count() == expected, "unexpected application function count")
    for _ = 1, expected do
        local id = named()
        assert(not ids[id], "shadowed application ID")
        ids[id] = true
    end
    assert(count() == 0, "unexpected application declarations")
    local app = data:sub(start, pos - 1)
    assert(count() == 1, "expected one hints run")
    local hints = u32()
    assert(u32() == 0, "oversized hints")
    take(hints)
    assert(take(8) == string.rep("\0", 8), "unexpected zero fill")
    take(8) -- checksum verified by the compiler
    assert(pos == #data + 1, "trailing MIR bytes")
    return data:sub(1, 13), app, start, core, declarations
end

local data = read(arg[1])
local header, app, start, core, declarations = project(data)
local function literal(name, s)
    return name .. " = [ " .. table.concat({s:byte(1, #s)}, ", ") .. " ]"
end
print(("MIR application at file offset %d, %d bytes after %d functions and %d declarations")
    :format(start - 1, #app, core, declarations))

local proof = read(arg[2])
local function check_literal(name, bytes)
    assert(proof:find("\n" .. literal(name, bytes) .. "\n", 1, true),
           "different " .. name .. " bytes")
end
check_literal("header", header)
local name = fixture == "control" and "variant" or "application"
check_literal(name, app)
-- These tests exercise the reader without relying on the file digest.
local function refuse(bytes, reason)
    local ok, message = pcall(project, bytes)
    assert(not ok and message:find(reason, 1, true), "expected " .. reason)
end
-- The first core ID immediately follows the long count at bytes 14-18.
assert(data:byte(14) == 255)
refuse(data:sub(1, 18) .. app:sub(2, 9) .. data:sub(27), "shadowed application ID")
refuse(data:sub(1, start - 1) .. "\2" .. data:sub(start + 1), "unexpected application function count")
refuse(data:sub(1, -2), "truncated record")
refuse(data .. "\0", "trailing MIR bytes")
local ok, message = pcall(check_literal, name, app:sub(1, -2) .. "\1")
assert(not ok and message:find("different " .. name .. " bytes", 1, true))
print("MIR header and application match. Shadowing, count, framing and byte mutations detected.")
