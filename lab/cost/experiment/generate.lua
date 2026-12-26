-- SPDX-License-Identifier: AGPL-3.0-only
-- Read every id as text. These are too wide to round-trip through a Lua number.
local limits = assert(...)
local rows, by_name, ids = {}, {}, {}
for line in io.lines(limits) do
    local depth, name, id, n, limit, access, arity, calls =
        line:match("^(%d+) ([%w_]+) (%d+) (%d+) (%d+) (%a+) (%d+) ?(.*)$")
    assert(name and not by_name[name] and not ids[id], line)
    assert(access == "pub" or access == "local", line)
    local row = {
        depth = tonumber(depth), name = name, id = id, steps = n, limit = limit,
        library = access == "pub" and "pb3b" or "pb3b.crate",
        args = assert(({ "a", "a b", "a b c", "a b c d" })[tonumber(arity)]),
        children = {},
    }
    for callee in calls:gmatch("%S+") do
        local child = assert(by_name[callee], callee)
        assert(child.depth < row.depth, line)
        table.insert(row.children, child)
    end
    by_name[name], ids[id] = row, true
    table.insert(rows, row)
end
assert(#rows == 52)

local function emit(pattern, ...)
    print((pattern:format(...)))
end

print([[from RattleGenerated.Prelude use ThisTarget
mod Experiment ⦃this_target : ThisTarget⦄ where
from Rattle.pb3b.crate.proofs.Types use prepared, same
from Rattle.pb3b.crate.proofs.Bundle use Proof, item, call
from Rattle.pb3b.crate.proofs.Plan use Prices
from Rattle.pb3b.crate.proofs.Result use Result, prove
from Rattle.pb3b.mir use Glyph, Decoded
from RattleGuarantees.Crates use CrateCode, link
from RattleDenotation.Program use Program
from RattleLanguage.Types use Declarations
from RattleLanguage.Target use x86_64
from Prim.Native.Nat use ℕ, suc, ◌≤◌
from std.List use [], ◌∷◌
from std.Option use none, some
from std.Path use refl, ◌≡◌, ◌∙◌]])
for _, f in ipairs(rows) do
    emit("from Rattle.pb3b.crate.src use %s", f.name)
    emit("from Rattle.%s.contracts use %s-cost-steps, %s-cost-mem_bytes",
        f.library, f.name, f.name)
end

print([[
pub record Matches (P : Program) (j : ℕ) : Type 0 where
  pub target : P.declarations.target ≡ x86_64
  pub depth : P.declarations.limits.max_type_depth ≡ suc j
  pub glyph : P.declarations.types 11223519118456651408 ≡ some Glyph
  pub decoded : P.declarations.types 188043983683440584 ≡ some Decoded]])
for _, f in ipairs(rows) do
    emit("  pub at_%s : P.functions %s ≡ some %s", f.name, f.id, f.name)
end

local function successors(steps)
    return ("(suc "):rep(steps) .. "r" .. (")"):rep(steps)
end

print([[
mod _ (P : Program) (j : ℕ) (h : Matches P j) where
  abbrev d : Declarations
  d = prepared (prepared P.declarations 188043983683440584 Decoded j) 11223519118456651408 Glyph j
  agrees : d ≡ P.declarations
  agrees = same (prepared P.declarations 188043983683440584 Decoded j) 11223519118456651408 Glyph j h.glyph refl refl
           ∙ same P.declarations 188043983683440584 Decoded j h.decoded h.target h.depth]])
for _, f in ipairs(rows) do
    local rank = successors(f.depth)
    emit("  abbrev book_%s : (r : ℕ) → Prices P %s", f.name, rank)
    emit("  book_%s r =", f.name)
    for _, g in ipairs(f.children) do
        emit("    item P %s %s %s %s (paid_%s %s) (",
            rank, g.id, g.steps, g.name, g.name, successors(f.depth - g.depth - 1))
    end
    emit("    (λ _. none)%s", (")"):rep(#f.children))
    emit("  paid_%s : (r : ℕ) → Proof P %s %s %s %s",
        f.name, successors(f.depth+1), f.id, f.name, f.steps)
    emit("  paid_%s r = call P %s %s %s %s (book_%s r) d agrees h.at_%s refl refl",
        f.name, rank, f.id, f.name, f.steps, f.name, f.name)
end

print("  pub record Limits {𝓁} : Type (𝓁 + 1) where")
for _, f in ipairs(rows) do
    emit("    pub limit_%s : Result P %s %s %s × (%s ≤ %s) ×",f.name,f.id,f.name,f.steps,f.steps,f.limit)
    emit("        (%s-cost-steps {𝓁} ≡ (λ g call %s. %s)) ×",f.name,f.args,f.limit)
    emit("        (%s-cost-mem_bytes {𝓁} ≡ (λ g call %s. 0))",f.name,f.args)
end
print("  pub all {𝓁} : Limits {𝓁}\n  all = record {")
for _, f in ipairs(rows) do
    emit("    limit_%s = (prove P %s %s %s %d (paid_%s 0), omega, refl, refl);",
        f.name,f.id,f.name,f.steps,f.depth+1,f.name)
end
print([[  }

abbrev pub example : CrateCode
example = record {
  types = [ (11223519118456651408, Glyph), (188043983683440584, Decoded) ];
  impls = [];
  statics = [];
  thread_locals = [];
  functions = ]])
for _, f in ipairs(rows) do emit("    (%s, %s) ∷", f.id, f.name) end
print([[    [];
}
abbrev pub program : Program
program = link x86_64 (record { max_type_depth = 1 }) (λ _. none) [ example ]
pub fits : Matches program 0
fits = record {
  target = refl; depth = refl; glyph = refl; decoded = refl;]])
for _, f in ipairs(rows) do emit("  at_%s = refl;", f.name) end
print([[}
pub concrete {𝓁} : Limits {𝓁} program 0 fits
concrete = all program 0 fits]])
