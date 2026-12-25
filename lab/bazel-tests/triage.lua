-- Copyright 2026 Peter Marreck / Mecha LLC
-- SPDX-License-Identifier: AGPL-3.0-only
--
-- Groups the failures of a Bazel run by cause, so that nobody has to read each log: tests that failed, and steps that
-- failed to build something, whose tests then never ran.
-- usage: luajit triage.lua BAZEL_LOG TESTLOGS_FOLDER [CPU_FLAGS_FILE]
-- It prints each group with its tests, largest first, and exits with 1 if any test failed. A test with no log is its
-- own group. A cause is a guess by the log's text: read one log of each group.

local bazel_log, testlogs, cpuinfo = arg[1], arg[2], arg[3] or "/proc/cpuinfo"
if not testlogs then io.stderr:write("usage: luajit triage.lua BAZEL_LOG TESTLOGS_FOLDER [CPU_FLAGS_FILE]\n") os.exit(2) end

local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- Bazel names a failure at once in a `FAIL:` line, and again in its summary.
local function failures(log)
  local seen, list = {}, {}
  for line in log:gmatch("[^\r\n]+") do
    local name = line:match("^FAIL: (//%S+)") or line:match("^(//%S+)%s+FAILED") or line:match("^(//%S+)%s+TIMEOUT")
      or line:match("^TIMEOUT: (//%S+)")
    if name and not seen[name] then
      seen[name] = true
      list[#list + 1] = name
    end
  end
  return list
end

-- A step that fails has an `ERROR:` line with what it did, and its output below that, up to the next such line.
local function build_failures(log)
  local list, seen, open = {}, {}, nil
  for line in log:gsub("\27%[[%d;]*[mK]", ""):gmatch("[^\r\n]+") do
    local what = line:match("^ERROR: %S+BUILD[%w%.]*:%d+:%d+: (.-) failed: %(")
    if what then
      open = not seen[what] and { name = what, why = "no output" } or nil
      if open then seen[what] = true list[#list + 1] = open end
    elseif open and open.why == "no output" and (line:find("^error") or line:find(": cannot find ") or line:find(": error: ")) then
      open.why = line
    end
  end
  return list
end

local flags = " " .. ((read(cpuinfo) or ""):match("\nflags%s*:([^\n]*)") or "") .. " "
local has_avx512 = flags:find(" avx512_vbmi2 ", 1, true) ~= nil

-- What differs between two logs of one cause: folders, numbers, and the header that Bazel puts first.
local function normal(line)
  return (line:gsub("/[%w%._%-/]+/", ".../"):gsub("0x%x+", "N"):gsub("%d+", "N"):gsub("%s+", " "):gsub("^ ", ""):sub(1, 140))
end

local KNOWN = {
  { "exited with 132", function() return not has_avx512 end,
    "illegal instruction, and this processor has no AVX-512: run it on one that has (or the program aborted)" },
  { "^%+[%w_%-]+: false", function() return true end,
    "a program that the test builds wasn't written: is the file that it writes over read-only?" },
  { "No space left on device", function() return true end, "the disk is full" },
  { "[Cc]annot allocate memory", function() return true end, "out of memory" },
}

local function cause(log)
  local lines = {}
  for line in log:gmatch("[^\r\n]+") do lines[#lines + 1] = line end
  for _, known in ipairs(KNOWN) do
    for _, line in ipairs(lines) do
      if line:find(known[1]) and known[2]() then return known[3] end
    end
  end
  for _, line in ipairs(lines) do
    if line:find("^error") or line:find("^expected") or line:find("^FAILED") or line:find("^FAIL ") then return normal(line) end
  end
  for i = #lines, 1, -1 do
    local is_header = lines[i]:find("^%-+$") or lines[i]:find("^Executing tests from") or lines[i]:find("^exec %${PAGER")
    if not is_header then return "last line: " .. normal(lines[i]) end
  end
  return "it printed nothing, or it didn't finish in time"
end

local whole = assert(read(bazel_log), "can't read " .. bazel_log)
local failed, unbuilt = failures(whole), build_failures(whole)
local groups, order = {}, {}
for _, name in ipairs(failed) do
  local log = read(testlogs .. "/" .. name:sub(3):gsub(":", "/") .. "/test.log")
  local why = log and cause(log) or "no log"
  if not groups[why] then groups[why] = {} order[#order + 1] = why end
  table.insert(groups[why], name)
end
for _, step in ipairs(unbuilt) do
  local why = "not built: " .. normal(step.why)
  if not groups[why] then groups[why] = {} order[#order + 1] = why end
  table.insert(groups[why], step.name)
end
table.sort(order, function(a, b) if #groups[a] ~= #groups[b] then return #groups[a] > #groups[b] end return a < b end)
print(#failed .. " tests failed, " .. #unbuilt .. " steps failed, " .. #order .. " causes")
for _, why in ipairs(order) do
  table.sort(groups[why])
  print("\n" .. #groups[why] .. "  " .. why)
  for i, name in ipairs(groups[why]) do
    if i > 5 then print("     and " .. #groups[why] - 5 .. " more") break end
    print("     " .. name)
  end
end
os.exit(#failed + #unbuilt == 0 and 0 or 1)
