-- Two atomic operations, then a join. Replay validates every event.
local function run(order,x,y,op,budget)
  if order ~= "AB" and order ~= "BA" then return nil end
  local total, trace = 0, ""
  for who in order:gmatch(".") do
    if budget == 0 then return "abort",trace end
    budget = budget-1
    local v = who=="A" and x or y
    total = op=="add" and total+v or v
    trace = trace..who.."="..total.." "
  end
  return total,trace
end
assert(not run("AA",1,2,"add",2))
for x=0,15 do for y=0,15 do
  local a,t = run("AB",x,y,"add",2)
  local b,u = run("BA",x,y,"add",2)
  assert(a == x+y and a == b and t ~= u)
  assert(run("AB",x+1,y,"add",2) ~= a)
  assert(run("AB",x,y,"add",1) == "abort")
  local value,trace = run("AB",x,y,"add",2)
  assert(value == a and trace == t)
  assert((run("AB",x,y,"set",2) == run("BA",x,y,"set",2)) == (x == y))
end end

-- Store buffering litmus. A and B each issue a store of 1, then read
-- the other location. Lower-case events drain the issuing CPU's buffer.
local function litmus(order)
  local issued,mem,reads = {},{a=0,b=0},{}
  for op in order:gmatch(".") do
    if op=="A" or op=="B" then issued[op]=true
    elseif op=="a" or op=="b" then
      if not issued[op:upper()] then return nil end
      mem[op]=1
    elseif op=="X" and issued.A then reads.X=mem.b
    elseif op=="Y" and issued.B then reads.Y=mem.a
    else return nil end
  end
  if not (mem.a==1 and mem.b==1 and reads.X and reads.Y) then return nil end
  return reads.X..reads.Y
end
for _,model in ipairs({"immediate","buffered"}) do
  local outcomes,total = {},0
  local function visit(prefix,remaining)
    if #remaining==0 then
      local result=litmus(prefix)
      if result then outcomes[result]=prefix; total=total+1 end
    end
    for i=1,#remaining do
      local op=remaining:sub(i,i)
      local event=op
      if model=="immediate" and (op=="A" or op=="B") then event=op..op:lower() end
      visit(prefix..event,remaining:sub(1,i-1)..remaining:sub(i+1))
    end
  end
  visit("",model=="immediate" and "ABXY" or "ABXYab")
  assert(total == (model=="immediate" and 6 or 80))
  for _,k in ipairs({"01","10","11"}) do assert(litmus(outcomes[k])==k) end
  assert((outcomes["00"]~=nil)==(model=="buffered"))
  print(model,total,"both zero",outcomes["00"] or "unreachable")
end
