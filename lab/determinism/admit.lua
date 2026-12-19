-- Entire grammar, one function per line. Lower directly into a closed table.
-- @big_o {"function":"subset::admit","id":"effect_scan","n":"source bytes","work":"grammar matches","model":"O(n)"}
local function admit(source)
  local defs, seen = {}, {}
  for line in source:gmatch("[^\n]+") do
    local name, body = line:match("^fn ([a-z]+)%(x: u8%) %-> u8 { ([^{}]+) }$")
    if not name or defs[name] then return nil end
    local callee = body:match("^([a-z]+)%(x%)$")
    local mask = body:match("^x %^ (%d+)$")
    if callee then
      defs[name] = {call=callee}
    elseif body == "x" then
      defs[name] = {xor=0}
    elseif mask and #mask <= 3 and tonumber(mask) <= 255 then
      defs[name] = {xor=tonumber(mask)}
    else
      return nil
    end
  end
  local name = "entry"
  while name do
    if seen[name] or not defs[name] then return nil end
    seen[name] = true
    if defs[name].xor then break end
    name = defs[name].call
  end
  for key in pairs(defs) do if not seen[key] then return nil end end
  local mask = defs[name].xor
  return function(x)
    assert(type(x) == "number" and x >= 0 and x <= 255 and x%1 == 0)
    return bit.bxor(x,mask)
  end
end
return admit
