-- Check the actual contract definitions with the equivalent standalone imports.
-- Keep the body verbatim. The Rattle verdict separately checks the real prelude.
local file = assert(io.open("lab/pilot/specs/Lib.antt"))
assert(file:read("*l"):match("^from RattleGenerated%.Prelude use "))
print([=[from Prim.Native.Nat use ℕ, ◌≤◌, ◌+◌, ◌*◌, ◌/◌, ◌%◌
from std.List use List, [], ◌∷◌, ◌++◌, append_assoc, append-nil
from std.Bool use cond
from native.Bool use eqb, leb
from native.List use length
from std.Option use Option, none as None, some as Some
from std.Path use ap, refl, sym, ◌≡◌, ◌∙◌
from pilot.Table use Byte, glyph
use pilot.Table as T
use pilot.Codec as C]=])
print(file:read("*a"))
file:close()
print("abbrev pub index : Byte → ℕ")
for i=0,255 do print(("index T.b%d = %d"):format(i,i)) end
print("\npub spelling : (b : Byte) → bytes (get_or codes (index b) 0) ≡ glyph b")
for i=0,255 do print(("spelling T.b%d = refl"):format(i)) end
print([=[
pub recognized : (b : Byte) (tail out : List ℕ) →
  consume (glyph b ++ tail) 0 out ≡ consume tail 0 (out ++ [ index b ])]=])
for i=0,255 do print(("recognized T.b%d tail out = refl"):format(i)) end
print([=[
abbrev pub raw : List Byte → List ℕ
raw [] = []
raw (b ∷ bs) = index b ∷ raw bs

pub wire : (bs : List Byte) → encode (raw bs) ≡ C.encode bs
wire [] = refl
wire (b ∷ bs) = rw (spelling b, wire bs) refl

pub recover : (bs : List Byte) (out : List ℕ) →
  consume (C.encode bs) 0 out ≡ Some (out ++ raw bs)
recover [] out = ap Some (sym (append-nil out))
recover (b ∷ bs) out = recognized b (C.encode bs) out ∙
  recover bs (out ++ [ index b ]) ∙ ap Some (append_assoc out [ index b ] (raw bs))

pub contract-roundtrip : (bs : List Byte) → consume (encode (raw bs)) 0 [] ≡ Some (raw bs)
contract-roundtrip bs = rw (wire bs) (recover bs [])
]=])
print([=[
-- Charge one comparison at each visited table cell, stopping at first hit.
abbrev pub comparisons : ℕ → List ℕ → ℕ
comparisons w [] = 0
comparisons w (x ∷ xs) = 1 + cond (eqb w x) 0 (comparisons w xs)

pub search-bound : (w : ℕ) (xs : List ℕ) → comparisons w xs ≤ length xs
search-bound w [] = omega
search-bound w (x ∷ xs) = grind (search-bound w xs)

-- Mirror both early exits. An incomplete final word needs no further lookup.
abbrev pub charge : List ℕ → ℕ → ℕ
charge [] p = 0
charge (b ∷ bs) p =
  let w = p * 256 + b in
  cond (eqb b 0) 0 (comparisons w codes +
    elim (seek w 0 codes) [
      Some x ↦ charge bs 0
    | None ↦ cond (leb 65536 w) 0 (charge bs w) ])

pub bounded : (xs : List ℕ) (p : ℕ) → charge xs p ≤ 256 * length xs
bounded [] p = omega
bounded (b ∷ bs) p =
  let w = p * 256 + b in
  let h : comparisons w codes ≤ 256 = search-bound w codes in
  grind (h, bounded bs 0, bounded bs w)

pub decoder-cost : (bs : List Byte) → charge (C.encode bs) 0 ≤ 768 * length bs
decoder-cost bs = omega (bounded (C.encode bs) 0, (C.size bs).1)

pub reject-zero : (tail : List ℕ) → consume (0 ∷ tail) 0 [] ≡ None
reject-zero tail = refl

pub reject-space : consume [ 32 ] 0 [] ≡ None
reject-space = refl

pub reject-short : consume [ 194 ] 0 [] ≡ None
reject-short = refl

pub reject-overlong : consume [ 192, 128 ] 0 [] ≡ None
reject-overlong = refl
]=])
