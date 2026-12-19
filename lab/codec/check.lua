local glyphs, alphabet = {}, {}
for line in io.lines("lab/codec/character_map.txt") do
  if not line:match("^##") then
    local token = line:match("^%S+")
    if token then
      assert(not alphabet[token] and #token <= 3)
      glyphs[#glyphs+1], alphabet[token] = token, string.char(#glyphs)
    end
  end
end
assert(#glyphs == 256)
local codec = dofile("lab/codec/bytewise.lua")
local encode, decode = codec.encode, codec.decode
assert(encode("\0 #A") == "·␣♯A", "wrong canonical encoding")
assert(decode("") == "" and encode("") == "")
local pairs, stream = {}, {}
for a = 0, 255 do
  local x, gx = string.char(a), glyphs[a+1]
  assert(encode(x) == gx and decode(gx) == x)
  for i=1,#gx-1 do assert(decode(gx:sub(1,i)) == nil) end
  for b = 0, 255 do
    local y, gy = string.char(b), glyphs[b+1]
    local pair = x .. y
    assert(encode(pair) == gx .. gy and decode(gx .. gy) == pair)
    -- All raw wires of length one or two, including truncated prefixes.
    local expected = alphabet[pair] or
      (alphabet[x] and alphabet[y] and alphabet[x] .. alphabet[y])
    assert(decode(pair) == expected)
    pairs[#pairs+1], stream[#stream+1] = pair, gx .. gy
  end
  assert(decode(x) == alphabet[x])
end
for _,bad in ipairs({" ", "#", "\0", "\n", "\128", "\192\128", "\224\128\128",
    "\237\160\128", "\244\144\128\128", "😀", "�", "\239\128\128"}) do
  assert(not decode(bad) and not decode("A"..bad.."B") and not decode("A"..bad))
end
local raw, wire = table.concat(pairs), table.concat(stream)
assert(encode(raw) == wire and decode(wire) == raw)
assert(#wire == 242688 and #raw == 131072)
io.write(wire)

-- Check both handoff tables separately against the wire bytes.
local function inspect(path,pattern)
  local file = assert(io.open(path))
  local text = file:read("*a")
  file:close()
  local index = 0
  for literal in text:match("=%s*%[([^%]]+)%]"):gmatch(pattern) do
    index = index+1
    local packed = 0
    for octet in glyphs[index]:gmatch(".") do packed = packed*256+octet:byte() end
    assert(tonumber(literal) == packed, "table mismatch at "..(index-1))
  end
  assert(index==256)
end
inspect("lab/pilot/src/table.rt","0x%x+")
inspect("lab/pilot/specs/Lib.antt","%d+")
