-- Writes one AnTT theorem for each entry of the published character map, to append to proofs/Lib.antt.
-- usage: luajit published_map.lua CHARACTER_MAP [swap]     swap exchanges the first two, as a control
local map,seen={},{}
for line in io.lines(assert(arg[1])) do
    local glyph=line:match("^%s*(%S+)")
    if glyph and glyph:sub(1,2)~="##" then
        assert(not seen[glyph] and #glyph<=3)
        map[#map+1]=glyph
        seen[glyph]=true
    end
end
assert(#map==256)
if arg[2]=='swap' then map[1],map[2]=map[2],map[1] end
print()
for i,glyph in ipairs(map) do
    local name=("published_byte_%03d"):format(i-1)
    local bytes={}
    for j=1,#glyph do bytes[j]=glyph:byte(j) end
    print(("pub %s : encode_byte_list %d ≡ %s ∷ []"):format(name,i-1,table.concat(bytes," ∷ ")))
    print(name.." = refl")
end
