# LuaJIT and CPython on three small workloads

A one-off comparison of 2026-12-25, behind [why we script in LuaJIT](../README.md#why-we-build-with-nix-and-script-in-luajit). It says something about these programs, and it doesn't rank the languages.

LuaJIT 2.1.1774638290 and CPython 3.13.13, both from the nixpkgs revision in our `flake.lock`, on an AMD Ryzen Threadripper 3990X with Linux that was busy with other work. Each program repeats one function until its process has used 3 seconds of CPU time, on one core (`taskset -c 120`). Preparing the inputs is outside of that time. There were three rounds, with the languages in the same order in each.

| Workload | LuaJIT, median runs | CPython, median runs | Ratio |
|---|---|---|---|
| CRC-32 of 64 KiB, with a table | 11,414 | 271 | 42 |
| Primes below 100,000, plain loops | 2,803 | 268 | 10 |
| Counting 20,000 words | 1,852 | 920 | 2.0 |
| Primes, a tuned version in each | 12,891 | 4,485 | 2.9 |

Both languages gave equal results: 288540298, 9592 primes, and 997 words of which one occurs 26 times. The programs aren't the same in every step. Python's `split` makes a list where Lua's `gmatch` goes from match to match, the plain sieves fill their tables differently, and the tuned Python sieve stops marking at the square root.

With its JIT compiler off (`-joff`), LuaJIT ran the first three 780, 1,036 and 1,840 times.

Printing "ok" took about 1 ms of CPU time for LuaJIT and 16 ms for CPython, start and exit included. That is for context only: the script didn't check each exit status.

## The Lua program

```lua
-- usage: luajit bench.lua NAME SECONDS   (runs until SECONDS of CPU time are used)   or: NAME xN   (runs N times)
local bit = require "bit"
local band, bxor, rshift, tobit = bit.band, bit.bxor, bit.rshift, bit.tobit
local work = {}
-- Primes below 100,000.
function work.sieve()
  local n, count, s = 100000, 0, {}
  for i = 2, n - 1 do s[i] = true end
  for i = 2, n - 1 do
    if s[i] then count = count + 1 for j = i * i, n - 1, i do s[j] = false end end
  end
  return count
end
-- The same, tuned: bytes of C memory.
local ffi = require "ffi"
function work.sieve_best()
  local n, count = 100000, 0
  local s = ffi.new("uint8_t[?]", n)
  for i = 2, n - 1 do
    if s[i] == 0 then count = count + 1 for j = i * i, n - 1, i do s[j] = 1 end end
  end
  return count
end
-- CRC-32 of 65,536 bytes, with a table.
local crc_table = {}
for i = 0, 255 do local c = i for _ = 1, 8 do c = band(c, 1) == 1 and bxor(rshift(c, 1), tobit(0xEDB88320)) or rshift(c, 1) end crc_table[i] = c end
local bytes = {} for i = 0, 65535 do bytes[#bytes + 1] = string.char((i * 31 + math.floor(i / 7)) % 256) end
local data = table.concat(bytes)
function work.crc()
  local c = -1
  for i = 1, #data do c = bxor(crc_table[band(bxor(c, data:byte(i)), 255)], rshift(c, 8)) end
  return bxor(c, -1) % 4294967296
end
-- Counts 20,000 words in a table.
local words, x = {}, 1
for i = 1, 20000 do x = (x * 1103 + 12345) % 65536 words[i] = "w" .. x % 997 end
local text = table.concat(words, " ")
function work.words()
  local seen, most, kinds = {}, 0, 0
  for w in text:gmatch("%S+") do local n = (seen[w] or 0) + 1 seen[w] = n if n > most then most = n end if n == 1 then kinds = kinds + 1 end end
  return kinds * 100000 + most
end
local f, much = work[arg[1]], arg[2]
local fixed, runs, result = tonumber(much:match("^x(%d+)$")), 0, nil
if fixed then for _ = 1, fixed do result = f() end runs = fixed
else local stop = os.clock() + tonumber(much) repeat result = f() runs = runs + 1 until os.clock() >= stop end
print(string.format("%s %d runs, result %.0f", arg[1], runs, result))
```

## The Python program

Nothing in this repository runs it.

```python
# usage: python3 bench.py NAME SECONDS   (runs until SECONDS of CPU time are used)   or: NAME xN   (runs N times)
import sys, time

# Primes below 100,000.
def sieve():
    n, count = 100000, 0
    s = [True] * n
    for i in range(2, n):
        if s[i]:
            count += 1
            for j in range(i * i, n, i):
                s[j] = False
    return count

# The same, tuned: C code clears each run of multiples.
def sieve_best():
    n = 100000
    s = bytearray([1]) * n
    s[0] = s[1] = 0
    for i in range(2, int(n ** 0.5) + 1):
        if s[i]:
            s[i * i::i] = bytes(len(range(i * i, n, i)))
    return sum(s)

# CRC-32 of 65,536 bytes, with a table.
table = []
for i in range(256):
    c = i
    for _ in range(8):
        c = (c >> 1) ^ 0xEDB88320 if c & 1 else c >> 1
    table.append(c)
data = bytes((i * 31 + i // 7) % 256 for i in range(65536))
def crc():
    c, t = 0xFFFFFFFF, table
    for b in data:
        c = t[(c ^ b) & 255] ^ (c >> 8)
    return c ^ 0xFFFFFFFF

# Counts 20,000 words in a dict.
words, x = [], 1
for i in range(20000):
    x = (x * 1103 + 12345) % 65536
    words.append("w" + str(x % 997))
text = " ".join(words)
def count_words():
    seen, most, kinds = {}, 0, 0
    for w in text.split():
        n = seen.get(w, 0) + 1
        seen[w] = n
        if n > most: most = n
        if n == 1: kinds += 1
    return kinds * 100000 + most

f = {"sieve": sieve, "sieve_best": sieve_best, "crc": crc, "words": count_words}[sys.argv[1]]
much, runs = sys.argv[2], 0
if much[0] == "x":
    runs = int(much[1:])
    for _ in range(runs): result = f()
else:
    stop = time.process_time() + float(much)
    while True:
        result = f(); runs += 1
        if time.process_time() >= stop: break
print(f"{sys.argv[1]} {runs} runs, result {result}")
```

## All runs

`nojit` is LuaJIT with `-joff`.

```
round 1 luajit   sieve 2803 runs, result 9592
round 1 nojit    sieve 1036 runs, result 9592
round 1 python   sieve 265 runs, result 9592
round 1 luajit   crc 11414 runs, result 288540298
round 1 nojit    crc 780 runs, result 288540298
round 1 python   crc 275 runs, result 288540298
round 1 luajit   words 1853 runs, result 99700026
round 1 nojit    words 1807 runs, result 99700026
round 1 python   words 916 runs, result 99700026
round 1 python   sieve_best 4507 runs, result 9592
round 2 luajit   sieve 2734 runs, result 9592
round 2 nojit    sieve 1032 runs, result 9592
round 2 python   sieve 268 runs, result 9592
round 2 luajit   crc 11359 runs, result 288540298
round 2 nojit    crc 776 runs, result 288540298
round 2 python   crc 271 runs, result 288540298
round 2 luajit   words 1852 runs, result 99700026
round 2 nojit    words 1892 runs, result 99700026
round 2 python   words 926 runs, result 99700026
round 2 python   sieve_best 4506 runs, result 9592
round 3 luajit   sieve 2836 runs, result 9592
round 3 nojit    sieve 1040 runs, result 9592
round 3 python   sieve 274 runs, result 9592
round 3 luajit   crc 11459 runs, result 288540298
round 3 nojit    crc 797 runs, result 288540298
round 3 python   crc 271 runs, result 288540298
round 3 luajit   words 1842 runs, result 99700026
round 3 nojit    words 1840 runs, result 99700026
round 3 python   words 920 runs, result 99700026
round 3 python   sieve_best 4500 runs, result 9592
round 1 luajit   sieve_best 12613 runs, result 9592
round 1 python   sieve_best 4450 runs, result 9592
round 2 luajit   sieve_best 12918 runs, result 9592
round 2 python   sieve_best 4485 runs, result 9592
round 3 luajit   sieve_best 12891 runs, result 9592
round 3 python   sieve_best 4515 runs, result 9592
```
