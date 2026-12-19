local codec = dofile("lab/codec/bytewise.lua")
local rows = {}
for size in arg[2]:gmatch("%d+") do
  local n, samples = tonumber(size), {}
  local raw = ("A "):rep(arg[1] == "encode" and n/2 or n/4)
  local wire = ("A␣"):rep(#raw/2)
  local input, expected = raw, wire
  if arg[1] == "decode" then input, expected = wire, raw end
  assert(#input == n)
  for j=1,3 do
    local probes = 0
    local result = codec[arg[1]](input,function() probes = probes+1 end)
    assert(result == expected)
    samples[j] = probes
  end
  rows[#rows+1] = {size=n, samples={operations=samples}}
end
print(require("cjson").encode({schema="performance-measurement/v1",correct=true,
  build_mode="optimized",rows=rows}))
