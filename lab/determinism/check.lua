local admit = dofile("lab/determinism/admit.lua")
local function program(body)
  return "fn entry(x: u8) -> u8 { helper(x) }\nfn helper(x: u8) -> u8 { "..body.." }"
end
local pure = assert(admit(program("x ^ 42")))
for i=0,255 do assert(pure(i) == bit.bxor(i,42)) end
for _,effect in ipairs({"clock(x)", "random(x)", "ptr(x)", "ffi(x)", "entry(x)", "load(x)",
    "spawn(x)", "io(x)", "x + 1", "x / 0", "x ^ 256", "x; unsafe { read() }", "x as f32"}) do
  assert(not admit(program(effect)), "admitted "..effect)
end
assert(not admit(program("x")..program("x")))
assert(not admit(program("x").."\nextern fn evil();"))
print("Pure closure passed on 256 inputs, rejected unknown effects, cycles and malformed syntax")
