-- Writes one AnTT theorem for each entry of the published character map, to append to proofs/Lib.antt.
-- usage: luajit published_map.lua CHARACTER_MAP [swap|rows]    swap exchanges the first two. rows writes the reverse cases.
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

-- Build the reverse proof from the published map, independently of dec2 and dec3.
-- Each leaf asks AnTT to check the byte and its spelling by reduction. The
-- shape of the tree must agree with the order and splits in specs/Lib.antt.
if arg[2] == "rows" then
  local groups = { [2] = {}, [3] = {} }
  for index, glyph in ipairs(map) do
    local a, b, c = glyph:byte(1, 3)
    if b then
      local rows = groups[#glyph]
      rows[a] = rows[a] or {}
      table.insert(rows[a], { b = b, c = c, out = index - 1 })
    else
      assert(a == index - 1, "single-byte glyph must pass through unchanged")
    end
  end
  local function show(template,...)
    print(template:format(...))
  end
  for width=2,3 do
    local two = width == 2
    local args = two and "b" or "b c"
    local prefix = two and "b ∷ []" or "b ∷ c ∷ []"
    local leads = {}
    for a in pairs(groups[width]) do leads[#leads+1] = a end
    table.sort(leads)
    for _,a in ipairs(leads) do
      local row = groups[width][a]
      table.sort(row,function(x,y) return x.b < y.b or (x.b == y.b and (x.c or 0) < (y.c or 0)) end)
      local function entries(lo,hi)
        local count = 0
        for _,g in ipairs(row) do
          if g.b >= lo and g.b < hi then
            local tail = two and tostring(g.b) or (g.b.." "..g.c)
            show("    (pick%d %d %s %s %d omega refl",width,a,args,tail,g.out)
            count = count + 1
          end
        end
        show("    (miss (%d ∷ %s) %d)%s",a,prefix,width,(")"):rep(count))
      end
      print()
      show("row%d_%d : (%s : ℕ) → Right (%d ∷ %s) %d (dec%d_%d %s)",width,a,args,a,prefix,width,width,a,args)
      show("row%d_%d %s =",width,a,args)
      local cut = (two and a <= 200) and 160 or (width == 3 and a == 226 and 144)
      if cut then
        show("  choose (ltb b %d) (λ _.",cut)
        entries(0,cut)
        print("    )")
        entries(cut,256)
      else entries(0,256) end
    end
    show("\nright%d : (a %s : ℕ) → Right (a ∷ %s) %d (dec%d a %s)",width,args,prefix,width,width,args)
    show("right%d a %s =",width,args)
    for _,a in ipairs(leads) do
      show("  (lead%d a %s %d (row%d_%d %s)",width,args,a,width,a,args)
    end
    show("  (miss (a ∷ %s) %d)%s",prefix,width,(")"):rep(#leads))
  end
  return
end
assert(arg[2] == nil or arg[2] == "swap", "expected rows or swap")
if arg[2]=='swap' then map[1],map[2]=map[2],map[1] end
print()
for i,glyph in ipairs(map) do
    local name=("published_byte_%03d"):format(i-1)
    local bytes={}
    for j=1,#glyph do bytes[j]=glyph:byte(j) end
    print(("pub %s : encode_byte_list %d ≡ %s ∷ []"):format(name,i-1,table.concat(bytes," ∷ ")))
    print(name.." = refl")
end
