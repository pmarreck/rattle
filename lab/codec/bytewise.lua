-- Compile the fixed alphabet once. At each terminal go back to the root.
local root, forward = {}, {}
for line in io.lines("lab/codec/character_map.txt") do
  local glyph = line:match("^(%S+)")
  if glyph and glyph:sub(1,2) ~= "##" then
    local node = root
    for i=1,#glyph do
      local b = glyph:byte(i)
      assert(not node.value)
      node[b] = node[b] or {}
      node = node[b]
    end
    assert(not next(node))
    node.value = string.char(#forward)
    forward[#forward+1] = glyph
  end
end
assert(#forward == 256)

-- @big_o {"function":"bytewise::encode","id":"pb_encode","n":"input bytes","work":"forward table lookups","model":"O(n)"}
local function encode(raw, probe)
  local out = {}
  for i=1,#raw do
    local index = raw:byte(i)+1
    if probe then probe(index) end
    out[i] = forward[index]
  end
  return table.concat(out)
end

-- @big_o {"function":"bytewise::decode","id":"pb_decode","n":"wire bytes","work":"trie edge probes","model":"O(n)"}
local function decode(wire, probe)
  local out, node = {}, root
  for i=1,#wire do
    local b = wire:byte(i)
    if probe then probe(b) end
    node = node[b]
    if not node then return nil end
    if node.value then
      out[#out+1], node = node.value, root
    end
  end
  if node ~= root then return nil end
  return table.concat(out)
end

return {encode = encode, decode = decode}
