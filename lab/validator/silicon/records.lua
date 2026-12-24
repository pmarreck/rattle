-- Shared by the replays: reads hardware records strictly, and writes numbers and lists for AnTT.
local M = {}

function M.refuse(...)
    io.stderr:write(string.format(...), "\n")
    os.exit(1)
end
local refuse = M.refuse

function M.read(path)
    local f = assert(io.open(path))
    local s = f:read("*a")
    f:close()
    return s
end

-- The constructors of a decoder's data type, in order, with their number of arguments.
function M.forms(decoder, name, prefix)
    local forms, arity = {}, {}
    local body = assert(M.read(decoder):match("pub data " .. name .. "[^\n]*\n(.-)\n\n"), name .. " not found")
    for line in body:gmatch("[^\n]+") do
        local form, rest = line:match("^  (" .. prefix .. "[%w_]+)%s*:%s*(.*)$")
        if form then
            local n = 0
            -- Each part before an arrow is `(a b : T)`, with one argument per name, or a type alone.
            for part in rest:gsub("%s*%-%-.*$", ""):gsub("→", "\1"):gmatch("([^\1]+)\1") do
                local names = part:match("^%s*%(([^:]-) : ")
                if names then for _ in names:gmatch("%S+") do n = n + 1 end else n = n + 1 end
            end
            forms[#forms + 1], arity[form] = form, n
        end
    end
    assert(#forms > 40, "too few forms")
    return forms, arity
end

-- `form_number`, by which a theorem says what the decoder has to find.
function M.form_numbers(forms, arity, name)
    local out = { "abbrev form_number : " .. name .. " → ℕ" }
    for i, f in ipairs(forms) do
        out[#out + 1] = "form_number " .. (arity[f] == 0 and f or "(" .. f .. (" _"):rep(arity[f]) .. ")") .. " = " .. i
    end
    return table.concat(out, "\n")
end

function M.is_hex(text, digits) return text:match("^%x+$") ~= nil and #text == digits end

-- Hexadecimal text to a decimal numeral, for numbers of any size.
function M.decimal(hex)
    assert(hex:match("^%x+$"), "not hexadecimal: " .. hex)
    local limbs = { 0 }
    for i = 1, #hex do
        local carry = tonumber(hex:sub(i, i), 16)
        for k = 1, #limbs do
            local v = limbs[k] * 16 + carry
            limbs[k] = v % 10000000
            carry = math.floor(v / 10000000)
        end
        if carry > 0 then limbs[#limbs + 1] = carry end
    end
    local out = { tostring(limbs[#limbs]) }
    for k = #limbs - 1, 1, -1 do out[#out + 1] = string.format("%07d", limbs[k]) end
    return table.concat(out)
end

-- Bytes in increasing order, as the number whose lowest byte is the first.
function M.little(hex)
    assert(#hex % 2 == 0)
    local out = {}
    for i = #hex - 1, 1, -2 do out[#out + 1] = hex:sub(i, i + 1) end
    return M.decimal(table.concat(out))
end

-- An AnTT list with one number for each `width` digits.
function M.list(hex, width, convert)
    local out = {}
    for i = 1, #hex, width do out[#out + 1] = convert(hex:sub(i, i + width - 1)) end
    return "[ " .. table.concat(out, ", ") .. " ]"
end

function M.bool(x) return x and "true" or "false" end

-- Reads the records. `fields(r)` gives the names that a record has to have. `check(r)` refuses a
-- record that contradicts itself. CASES lists every record by name.
function M.load(records, cases, arity, fields, check)
    local all, ids, source = {}, {}, nil
    for line in M.read(records):gmatch("[^\n]+") do
        local r, joined = {}, {}
        for k, v in line:gmatch("([%w_]+)=(%S+)") do
            if r[k] then refuse("Two %s in one record", k) end
            r[k] = v
            joined[#joined + 1] = k .. "=" .. v
        end
        if table.concat(joined, " ") ~= line then refuse("Stray text in a record") end
        if not (r.id and r.id:match("^[%w_]+$")) or ids[r.id] then refuse("Bad or repeated id %s", tostring(r.id)) end
        local known = {}
        for _, k in ipairs(fields(r)) do
            known[k] = true
            if not r[k] then refuse("No %s in %s", k, r.id) end
        end
        for k in pairs(r) do if not known[k] then refuse("Unknown field %s in %s", k, r.id) end end
        if not arity[r.form] then refuse("Unknown form %s in %s", r.form, r.id) end
        check(r)
        local from = r.cpu .. " " .. r.os .. " " .. r.date
        source = source or from
        if from ~= source then refuse("%s comes from %s, and the first record from %s", r.id, from, source) end
        ids[r.id] = true
        all[#all + 1] = r
    end
    local listed = {}
    for id in M.read(cases):gmatch("[^\n]+") do
        if listed[id] then refuse("Listed twice: %s", id) end
        listed[id] = true
        if not ids[id] then refuse("No record for the case %s", id) end
    end
    for id in pairs(ids) do if not listed[id] then refuse("Not in the list of cases: %s", id) end end
    return all
end

-- Every form needs a record, or a reason in `missing`. Gives the number of forms that have one.
function M.coverage(all, forms, missing)
    local seen, uncovered, count = {}, {}, 0
    for _, r in ipairs(all) do seen[r.form] = true end
    for _, f in ipairs(forms) do
        if seen[f] then count = count + 1 end
        if not seen[f] and not missing[f] then uncovered[#uncovered + 1] = f end
        if seen[f] and missing[f] then refuse("%s has a record and is listed as missing", f) end
    end
    if #uncovered > 0 then refuse("No hardware record for: %s", table.concat(uncovered, ", ")) end
    return count
end

function M.position(forms, form)
    for i, f in ipairs(forms) do if f == form then return i end end
end

-- Fills a template's marks and writes the module.
function M.write(template_path, output, marks)
    local text = M.read(template_path)
    for mark, value in pairs(marks) do
        local a, b = text:find(mark, 1, true)
        assert(a, "no " .. mark)
        text = text:sub(1, a - 1) .. value .. text:sub(b + 1)
    end
    local f = assert(io.open(output, "w"))
    f:write(text)
    f:close()
end

return M
