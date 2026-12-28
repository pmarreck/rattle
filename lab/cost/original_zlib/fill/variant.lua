-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0
-- Adapted upstream excerpts to add a loop counter and its proof obligations.
-- variant.lua DIR BUDGET: upstream's `inflate` with a local budget in Table::fill. No change to its signature or contract.
local dir, budget = arg[1], assert(tonumber(arg[2]))
local function edit(p, a, b)
  local f = assert(io.open(p)); local s = f:read("*a"); f:close()
  local i, j = s:find(a, 1, true); assert(i, p .. ": not found: " .. a); assert(not s:find(a, j + 1, true), p .. ": found twice")
  f = assert(io.open(p, "w")); f:write(s:sub(1, i - 1), b, s:sub(j + 1)); f:close()
end
local rt = dir .. "/src/table.rt"
edit(rt, "        self.clear();\n        'levels: while self.bits < bits {\n", "        self.clear();\n        let mut fuel = " .. budget .. "u64;\n        'levels: while self.bits < bits {\n            fuel -= 1;\n")
edit(rt, "            'symbols: while k < self.code.first[self.bits + 1] as usize {\n", "            'symbols: while k < self.code.first[self.bits + 1] as usize {\n                fuel -= 1;\n")
local inv = dir .. "/proofs/Invariants/Table.antt"
edit(inv, "      × SameCode now.args.self.old now.self.old;\n", "      × SameCode now.args.self.old now.self.old\n      × (now.fuel + now.self.old.bits + get_or now.self.old.code.first (now.self.old.bits + 1) 0\n          ≡ " .. budget .. " + get_or now.self.old.code.first 1 0);\n")
edit(inv, "      × get_or t.code.first t.bits 0 ≤ now.k;\n", "      × get_or t.code.first t.bits 0 ≤ now.k\n      × (now.k ≤ get_or t.code.first (t.bits + 1) 0)\n      × (now.fuel + t.bits + now.k ≡ " .. budget .. " + get_or t.code.first 1 0);\n")
edit(inv, "from native.List use get_or\n", "from native.List use get_or\nfrom std.Path use ◌≡◌\n")
