#!/usr/bin/env bash
# Freshly compiles both validator fixtures (`buf_xor.rt` and `slice_vertical.rt`)
# from Rattle source through `filter mir` -> `arm64-emit linux` -> `llvm-mc` -> `ld.lld`
# and asserts BIT-FOR-BIT byte equality against the serialized MIR and linked ELF64
# byte arrays proved inside `Witness.antt` and `WitnessSlice.antt`.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

EMIT="${ARM64_EMIT:-$(nix build --no-link --print-out-paths .#packages.x86_64-linux.arm64-emit)/bin/arm64-emit}"
if [[ -z ${MIR_FILTER:-} ]]; then
  DET="$(nix build --no-link --print-out-paths .#packages.x86_64-linux.deterministic)/bin/deterministic"
  MIR_FILTER="$(sed -n 's/.*MIR_FILTER=\([^[:space:]]*\).*/\1/p' "$DET" | head -n 1)"
fi
FILTER=$MIR_FILTER
LLVM_BIN="${LLVM_BIN:-$(nix build --no-link --print-out-paths nixpkgs#llvmPackages.llvm)/bin}"
LLD_BIN="${LLD_BIN:-$(nix build --no-link --print-out-paths nixpkgs#llvmPackages.lld)/bin}"

verify_one() {
  local src=$1 mode=$2 witness=$3 mir_hdr_sym=$4 mir_app_sym=$5 elf_sym=$6
  local name
  name=$(basename "$src" .rt)
  cp "$src" "$work/main.rt"
  tar --format=ustar --dereference --hard-dereference -cf - -C rattle/library/core src -C "$work" main.rt |
    "$FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core > "$work/$name.mir"
  if [[ $mode == default ]]; then
    "$EMIT" linux < "$work/$name.mir" > "$work/$name.s"
  else
    "$EMIT" linux --simd "$mode" < "$work/$name.mir" > "$work/$name.s"
  fi
  "$LLVM_BIN/llvm-mc" -triple=aarch64-linux-musl -filetype=obj "$work/$name.s" -o "$work/$name.o"
  "$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/$name.o" -o "$work/$name.elf"

  MIR="$work/$name.mir" ELF="$work/$name.elf" WITNESS="$witness" \
    HDR_SYM="$mir_hdr_sym" APP_SYM="$mir_app_sym" ELF_SYM="$elf_sym" luajit -e '
    local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
    local data = read_all(os.getenv("MIR"))
    local elf  = read_all(os.getenv("ELF"))
    local wit  = read_all(os.getenv("WITNESS"))
    local pos = 1
    local function take(n) pos = pos + n; return data:sub(pos - n, pos - 1) end
    local function u32() local a,b,c,d = take(4):byte(1,4); return a + 256*(b + 256*(c + 256*d)) end
    local function count() local n = take(1):byte(); return n == 255 and u32() or n end
    local function named() local id = take(8); local nm = take(count()); local body = take(u32()); return id, nm, body end
    take(12); assert(count() == 2)
    local core_n = count(); for _=1,core_n do named() end
    local core_d = count(); for _=1,core_d do named() end
    local app_start = pos
    local app_n = count(); for _=1,app_n do named() end
    assert(count() == 0)
    local app = data:sub(app_start, pos - 1)
    local hdr = data:sub(1, 13)
    local function check_sym(sym, expected)
      local body = wit:match(sym .. "%s*=%s*%[([^%]]*)%]")
      assert(body, "missing symbol " .. sym)
      local got = {}
      for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
      local got_s = table.concat(got)
      assert(got_s == expected, string.format("%s byte mismatch (got %dB, fresh %dB)", sym, #got_s, #expected))
    end
    check_sym(os.getenv("HDR_SYM"), hdr)
    check_sym(os.getenv("APP_SYM"), app)
    check_sym(os.getenv("ELF_SYM"), elf)
    print(string.format("VERIFIED bit-for-bit match: %s (hdr=%dB, app=%dB, elf=%dB)", os.getenv("WITNESS"), #hdr, #app, #elf))
  '
}

verify_one lab/backend/arm64/fixtures/buf_xor.rt default lab/validator/src/Witness.antt buf_xor_mir_header buf_xor_mir_app buf_xor_elf
verify_one lab/validator/fixtures/slice_vertical.rt scalar lab/validator/src/WitnessSlice.antt slice_mir_header slice_mir_app slice_elf
verify_one lab/backend/arm64/fixtures/simd_nonzero_start.rt neon lab/validator/src/WitnessNeon.antt neon_mir_header neon_mir_app neon_elf

# Stage 3: Verify real 1,824-byte Darwin Mach-O 64-bit SME2 object bit-for-bit!
cp lab/backend/arm64/fixtures/simd_nonzero_start.rt "$work/main.rt"
tar --format=ustar --dereference --hard-dereference -cf - -C rattle/library/core src -C "$work" main.rt |
  "$FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core > "$work/simd_sme2.mir"
"$EMIT" darwin < "$work/simd_sme2.mir" > "$work/simd_sme2.s"
"$LLVM_BIN/llvm-mc" -triple=arm64-apple-macos14.0 -filetype=obj "$work/simd_sme2.s" -o "$work/simd_sme2.o"
MACHO="$work/simd_sme2.o" WITNESS="lab/validator/src/WitnessSme2.antt" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local obj = read_all(os.getenv("MACHO"))
  local wit = read_all(os.getenv("WITNESS"))
  local body = assert(wit:match("sme2_macho%s*=%s*%[([^%]]*)%]"), "missing sme2_macho")
  local got = {}
  for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
  local got_s = table.concat(got)
  assert(got_s == obj, string.format("sme2_macho mismatch (got %dB, fresh %dB)", #got_s, #obj))
  print(string.format("VERIFIED bit-for-bit match: %s (macho=%dB)", os.getenv("WITNESS"), #obj))
'

# Stage 4: Verify real 1,952-byte linked x86-64 Linux AVX2 ELF64 bit-for-bit!
X64_EMIT="${X64_EMIT:-$(nix build --no-link --print-out-paths .#packages.x86_64-linux.x86_64-emit)/bin/x86_64-emit}"
"$X64_EMIT" linux < "$work/simd_sme2.mir" > "$work/simd_x64.s"
"$LLVM_BIN/llvm-mc" -triple=x86_64-unknown-linux-musl -filetype=obj "$work/simd_x64.s" -o "$work/simd_x64.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/simd_x64.o" -o "$work/simd_x64.elf"
X64_ELF="$work/simd_x64.elf" WITNESS="lab/validator/src/WitnessX64.antt" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local elf = read_all(os.getenv("X64_ELF"))
  local wit = read_all(os.getenv("WITNESS"))
  local body = assert(wit:match("x64_simd_elf%s*=%s*%[([^%]]*)%]"), "missing x64_simd_elf")
  local got = {}
  for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
  local got_s = table.concat(got)
  assert(got_s == elf, string.format("x64_simd_elf mismatch (got %dB, fresh %dB)", #got_s, #elf))
  print(string.format("VERIFIED bit-for-bit match: %s (x64_elf=%dB)", os.getenv("WITNESS"), #elf))
'

# Stage 5: The MIR and linked ELF64s of `conjunction_77`. The linked MH_EXECUTE isn't rebuilt here.
cp lab/validator/conjunction_77/src/main.rt "$work/main.rt"
tar --format=ustar --dereference --hard-dereference -cf - -C rattle/library/core src -C "$work" main.rt |
  "$FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core > "$work/c77.mir"
"$X64_EMIT" linux < "$work/c77.mir" > "$work/c77_x64.s"
"$LLVM_BIN/llvm-mc" -triple=x86_64-unknown-linux-musl -filetype=obj "$work/c77_x64.s" -o "$work/c77_x64.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/c77_x64.o" -o "$work/c77_x64.elf"
"$EMIT" linux --simd neon < "$work/c77.mir" > "$work/c77_neon.s"
"$LLVM_BIN/llvm-mc" -triple=aarch64-linux-musl -filetype=obj "$work/c77_neon.s" -o "$work/c77_neon.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/c77_neon.o" -o "$work/c77_neon.elf"
MIR="$work/c77.mir" X64="$work/c77_x64.elf" NEON="$work/c77_neon.elf" WITNESS="lab/validator/src/WitnessConj77.antt" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local data = read_all(os.getenv("MIR"))
  local wit  = read_all(os.getenv("WITNESS"))
  local pos = 1
  local function take(n) pos = pos + n; return data:sub(pos - n, pos - 1) end
  local function u32() local a,b,c,d = take(4):byte(1,4); return a + 256*(b + 256*(c + 256*d)) end
  local function count() local n = take(1):byte(); return n == 255 and u32() or n end
  local function named() local id = take(8); local nm = take(count()); local body = take(u32()); return id, nm, body end
  take(12); assert(count() == 2)
  local core_n = count(); for _=1,core_n do named() end
  local core_d = count(); for _=1,core_d do named() end
  local app_start = pos
  local app_n = count(); for _=1,app_n do named() end
  assert(count() == 0)
  local function check_sym(sym, expected)
    local body = assert(wit:match(sym .. "%s*=%s*%[([^%]]*)%]"), "missing " .. sym)
    local got = {}
    for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
    local got_s = table.concat(got)
    assert(got_s == expected, string.format("%s mismatch (got %dB, fresh %dB)", sym, #got_s, #expected))
  end
  check_sym("c77_mir_header", data:sub(1, 13))
  check_sym("c77_mir_app", data:sub(app_start, pos - 1))
  check_sym("c77_x64_elf", read_all(os.getenv("X64")))
  check_sym("c77_neon_elf", read_all(os.getenv("NEON")))
  print("VERIFIED bit-for-bit match: lab/validator/src/WitnessConj77.antt (MIR + x64_elf=2280B + neon_elf=1856B)")
'

# The functions of `core` that the evaluator runs have to be the ones in the real MirFile.
MIR="$work/c77.mir" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local bytes = {}
  for n in assert(read_all("lab/validator/src/MirCore.antt"):match("core_mir%s*=%s*%[([^%]]*)%]")):gmatch("%d+") do
    bytes[#bytes + 1] = string.char(tonumber(n))
  end
  local function reader(s)
    local pos, r = 1, {}
    function r.take(n) assert(pos + n - 1 <= #s, "truncated"); pos = pos + n; return s:sub(pos - n, pos - 1) end
    function r.u32() local a, b, c, d = r.take(4):byte(1, 4); return a + 256 * (b + 256 * (c + 256 * d)) end
    function r.count() local n = r.take(1):byte(); return n == 255 and r.u32() or n end
    function r.record() local from = pos; local id = r.take(8); r.take(r.count()); r.take(r.u32()); return id, s:sub(from, pos - 1) end
    function r.done() return pos == #s + 1 end
    return r
  end
  local mir = reader(read_all(os.getenv("MIR"))); mir.take(12); assert(mir.count() == 2)
  local real = {}
  for _ = 1, mir.count() do local id, record = mir.record(); real[id] = record end
  local ours = reader(table.concat(bytes)); local n = ours.count(); assert(n > 0)
  for _ = 1, n do local id, record = ours.record(); assert(real[id] == record, "a core record differs from the MirFile") end
  assert(ours.take(1) == "\0" and ours.done())
  print(string.format("VERIFIED %d core functions in lab/validator/src/MirCore.antt", n))
'
