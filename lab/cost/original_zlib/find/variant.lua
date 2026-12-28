-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0
-- Adapted upstream excerpts to add a loop counter and its proof obligations.
-- variant.lua DIR BUDGET: upstream's `common` with a local budget in Code::find. No change to its signature or contract.
local dir, budget = arg[1], assert(tonumber(arg[2]))
local function edit(p, a, b)
  local f = assert(io.open(p)); local s = f:read("*a"); f:close()
  local i, j = s:find(a, 1, true); assert(i, p .. ": not found"); assert(not s:find(a, j + 1, true), p .. ": found twice")
  f = assert(io.open(p, "w")); f:write(s:sub(1, i - 1), b, s:sub(j + 1)); f:close()
end
edit(dir .. "/src/code.rt", "        let mut length = 15;\n        while code", "        let mut length = 15;\n        let mut fuel = " .. budget .. "u64;\n        while code")
edit(dir .. "/src/code.rt", "while code < self.used[length - 1] {\n", "while code < self.used[length - 1] {\n            fuel -= 1;\n")
local inv = dir .. "/proofs/Invariants/Code.antt"
edit(inv, "from Rattle.lemmas.specs.Base use get_or, length, ◌-◌, ◌<◌, ◌≤◌", "from Rattle.lemmas.specs.Base use get_or, length, ◌+◌, ◌-◌, ◌<◌, ◌≡◌, ◌≤◌")
edit(inv, "(now.code < get_or now.self.now.used now.length 0);", "(now.code < get_or now.self.now.used now.length 0) × (now.fuel + 15 ≡ " .. budget .. " + now.length);")
