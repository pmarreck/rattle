-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0
-- Adapted upstream excerpts to add a loop counter and its proof obligations.
-- proofs.lua DIR: the three missing steps, and two more parts in one case of upstream's own proof.
local p = arg[1] .. "/proofs/Table.antt"
local f = assert(io.open(p)); local s = f:read("*a"); f:close()
local function edit(a, b) local i, j = s:find(a, 1, true); assert(i, a); assert(not s:find(a, j + 1, true), a); s = s:sub(1, i - 1) .. b .. s:sub(j + 1) end
edit("from Rattle.lemmas.specs.Base use inl, inr, read_at, ◌%◌, ◌^◌, ◌≡◌\n",
  "from Rattle.common.types use code-Code as Code\nfrom Rattle.lemmas.specs.Base use get_or, inl, inr, read_at, ℕ, ◌%◌, ◌+◌, ◌^◌, ◌≡◌, ◌≤◌\nfrom Rattle.lemmas.specs.Counts use below_most, below_rises\n")
edit("k.symbols.invariant.0, grind_qf, omega)\n", "k.symbols.invariant.0, grind_qf, omega, omega read, omega)\n")
s = s .. [[

-- ---- the budget of `fill`: a unit for each level, and one for each symbol

-- The boundaries ascend, up to 288.
most : (c : Code) → Canonical c → (l : ℕ) → 1 ≤ l → l ≤ 16 → get_or c.first l 0 ≤ 288
most c h l lo hi = omega (h.first l lo hi, below_most (lengths_of c) l, h.few)

ascends : (c : Code) → Canonical c → (l : ℕ) → 1 ≤ l → l ≤ 15
    → get_or c.first l 0 ≤ get_or c.first (l + 1) 0
ascends c h l lo hi =
    omega (h.first l lo omega, h.first (l + 1) omega omega, below_rises (lengths_of c) l (l + 1) omega)

pub table-impl-Table-fill-overflow_sub-fuel : needs.table-impl-Table-fill-overflow_sub-fuel-goal
table-impl-Table-fill-overflow_sub-fuel k =
    omega (most _ k.levels.invariant.0.canonical (k.levels.self.bits + 1) omega omega)

pub table-impl-Table-fill-symbols-init : needs.table-impl-Table-fill-symbols-init-goal
table-impl-Table-fill-symbols-init k =
    let c = k.levels.invariant.0.canonical in
    let up = ascends _ c (k.levels.self.bits + 1) omega omega in
    grind (ops, up, most _ c (k.levels.self.bits + 1) omega omega)

pub table-impl-Table-fill-overflow_sub-fuel-2 : needs.table-impl-Table-fill-overflow_sub-fuel-2-goal
table-impl-Table-fill-overflow_sub-fuel-2 k =
    let c : Canonical k.borrow-widen.new.code = rw k.symbols.invariant.1.0 k.requires.canonical in
    omega (read, most _ c (k.borrow-widen.new.bits + 1) omega omega)
]]
f = assert(io.open(p, "w")); f:write(s); f:close()
