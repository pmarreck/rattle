local glyphs = {}
for line in io.lines("lab/codec/character_map.txt") do
  if line:match("^%S") and not line:match("^##") then
    glyphs[#glyphs+1] = line:match("^%S+")
  end
end
assert(#glyphs == 256)
print([=[from Prim.Native.Nat use ℕ, ◌≤◌
from native.Bool use eqb
from native.List use length, get_or, drop
from std.Bool use cond, false
from std.List use List, [], ◌++◌, ◌∷◌
from std.Option use Option, none, some
from std.Path use refl, ◌≡◌

pub data Byte : Type 0 where]=])
for i=0,255 do print(("  b%d : Byte"):format(i)) end
print("\nabbrev pub glyph : Byte → List ℕ")
for i,g in ipairs(glyphs) do
  print(("glyph b%d = [ %s ]"):format(i-1,table.concat({g:byte(1,-1)},", ")))
end
print("\npub width : (b : Byte) → (1 ≤ length (glyph b)) × (length (glyph b) ≤ 3)")
for i=0,255 do print(("width b%d = (omega, omega)"):format(i)) end
-- Test the prefix against each literal. A non-octet sentinel distinguishes EOF.
-- Split the cases into blocks so the checker has shallow terms.
for k=15,0,-1 do
  print(("\nabbrev pub block%d : List ℕ → Option (Byte × List ℕ)\nblock%d xs ="):format(k,k))
  for i=k*16,k*16+15 do
    local g = glyphs[i+1]
    local test = "true"
    for j=#g,1,-1 do
      local e = ("(eqb (get_or xs %d 256) %d)"):format(j-1,g:byte(j))
      test = j == #g and e or ("(cond "..e.." "..test.." false)")
    end
    print(("  cond %s (some (b%d, drop %d xs)) ("):format(test,i,#g))
  end
  print("  "..(k==15 and "none" or "block"..(k+1).." xs")..string.rep(")",16))
end
print([=[
abbrev pub peel : List ℕ → Option (Byte × List ℕ)
peel xs = block0 xs

pub prefix : (b : Byte) (xs : List ℕ) → peel (glyph b ++ xs) ≡ some (b, xs)]=])
for i=0,255 do print(("prefix b%d xs = refl"):format(i)) end
