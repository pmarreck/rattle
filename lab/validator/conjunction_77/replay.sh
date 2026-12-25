#!/usr/bin/env bash
# Single-Command Replay of the 77-Byte Program
# on ONE single Rattle source file (`lab/validator/conjunction_77/src/main.rt`):
#   * Non-vector-multiple 77-byte nonuniform buffer (`buf[0]=7`, `buf[1..76]=0x10`, `buf[76]=9`)
#   * Two compositional nonzero-start runtime-key kernels: XOR (`1..77`, `k1`) then ADD (`2..77`, `k2`)
#   * Exercises BOTH vector loops AND real scalar/predicated tails on AVX2, NEON, and Apple SME2
#
#   Step 1. Frontend `#![total]` + `#![bounded]` + two loop invariants + `ensures { result ≡ 171 }`
#           `rattle contracts` + `rattle theorem` prove source theorems and check cost limits.
#   Step 2. Frontend MFIC negative controls (each of the six limits lowered by one, and false
#           `ensures exact_exit { result ≡ 172 }` on `main` have to fail).
#   Step 3. Freshly compiles `conjunction_77/src/main.rt` and compares the MIR header, the app
#           crate and two ELF files with `WitnessConj77.antt`. Builds a separate object for optional
#           Mac execution.
#   Step 4. Nix binary checker with its negative controls.
#   Step 5. Executes freshly linked x86-64 AVX2 ELF64 natively on host (`exit = 171`) and optionally
#           links & executes freshly compiled Darwin Mach-O on physical Apple M4 Max (`--m4max`).
set -euo pipefail
set +f

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
RATTLE="${RATTLE:-$(command -v rattle || echo "$root/rattle/build/rattle")}"
RF="${RATTLE_LOGIC_RUNFILES:-$root/rattle/bazel-bin/tests/prover/bounded_test.sh.runfiles/_main}"
CHECKED_LOGIC="${RATTLE_CHECKED_LOGIC:-$root/rattle/bazel-bin/bazel/checked_linux_logic}"
LOGIC_HASHES="${RATTLE_LOGIC_HASHES:-$root/rattle/bazel-bin/bazel/linux_logic.hashes}"
CORE_DIR="${RATTLE_CORE_DIR:-$root/rattle/bazel-bin/library/core}"

LOGIC_ARGS=(
  --checked-logic "$CHECKED_LOGIC" --logic-hashes "$LOGIC_HASHES"
  --logic "std=$RF/antt/lib/src" --logic "native=$RF/antt/lib/native/src"
  --logic "collections=$RF/antt/port/collections/src" --logic "seplogic=$RF/antt/port/seplogic/src"
  --logic "RattleIntegers=$RF/logic/semantics/integers/src" --logic "RattleTrees=$RF/logic/semantics/trees/src"
  --logic "RattleIeee=$RF/logic/semantics/ieee/src" --logic "RattleLanguage=$RF/logic/semantics/language/src"
  --logic "RattleTypeCheck=$RF/logic/guarantees/typecheck/src" --logic "RattleMemory=$RF/logic/semantics/memory/src"
  --logic "RattleDenotation=$RF/logic/semantics/denotation/src" --logic "RattleMachine=$RF/logic/semantics/machine/src"
  --logic "RattleGuarantees=$RF/logic/guarantees/src" --logic "RattleLinuxInputs=$RF/logic/linux/inputs/src"
  --logic "RattleAssembly=$RF/logic/assembly/src" --logic "RattleRoutines=$RF/logic/routines/src"
  --logic "RattleCallTable=$RF/../+call_table+call_table/src" --logic "RattleLinux=$RF/logic/linux/calls/src"
  --logic "RattleAssertions=$RF/logic/assertions/src" --logic "RattleTriples=$RF/logic/triples/src"
  --logic "RattleOwnership=$RF/logic/ownership/src" --logic "RattleSpecs=$RF/logic/specs/src"
  --logic "RattleLinuxSignatures=$RF/logic/linux/signatures/src" --logic "RattleDescriptions=$RF/logic/descriptions/src"
  --logic "RattleGenerated=$RF/logic/generated/src" --logic "RattleSep=$RF/logic/sep/src"
  --logic "RattleTypes=$RF/logic/types/src" --logic "RattleContracts=$RF/logic/contracts/src"
  --logic "RattleStatements=$RF/logic/statements/src" --logic "RattleCoroutines=$RF/logic/coroutines/src"
  --logic "RattleTyping=$RF/logic/typing/src" --logic "RattleFutures=$RF/logic/futures/src"
  --logic "RattleGlue=$RF/logic/glue/src" --logic "reals=$RF/antt/lib/reals/src"
  --logic "RattleFloats=$RF/logic/floats/src" --logic "RattleForeign=$RF/logic/foreign/src"
  --logic "RattleSwapping=$RF/logic/swapping/src" --logic "text=$RF/antt/lib/native-text/src"
  --logic "RattleChecker=$RF/logic/checker/src" --logic "RattleLinuxDescriptors=$RF/logic/linux/descriptors/src"
  --logic "RattleReordering=$RF/logic/reordering/src" --logic "RattleLinuxHost=$RF/logic/linux/host/src"
)

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

echo "=== [1/5] Proving frontend #![total] + #![bounded] + 2 loop invariants + ensures { result == 171 } ==="
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$here/specs/Lib.antt" \
  --output "$work/app.contracts" "$here/src/main.rt"
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/app.contracts" \
  --antt "Invariants.antt=$here/proofs/Invariants.antt" \
  --antt "Lib.antt=$here/proofs/Lib.antt" \
  --output "$work/app.theorem" "$here/src/main.rt"
echo "PASS [1/5]: #![total] and ensures { result == 171 } proved, and the #![bounded] cost limits checked"

echo "=== [2/5] Frontend MFIC negative controls (each limit lowered by one & false exit 172) ==="
for limit in 'run steps 2186' 'run mem_bytes 312' 'run space 288' \
  'main steps 2350' 'main mem_bytes 468' 'main space 541'; do
  read -r name kind exact <<<"$limit"
  bad="$work/bad_${name}_$kind"
  sed "s/cost $kind { $exact }/cost $kind { $((exact - 1)) }/" "$here/src/main.rt" >"$bad.rt"
  if cmp -s "$here/src/main.rt" "$bad.rt"; then
    echo "ERROR: main.rt has no limit of $exact $kind" >&2
    exit 1
  fi
  "$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
    --crate-name app --library-crates core \
    --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
    --antt "Lib.antt=$here/specs/Lib.antt" \
    --output "$bad.contracts" "$bad.rt"
  rc=0
  "$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
    --crate-name app --library-crates core \
    --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
    --contracts "$bad.contracts" \
    --antt "Invariants.antt=$here/proofs/Invariants.antt" \
    --antt "Lib.antt=$here/proofs/Lib.antt" \
    --output "$bad.theorem" "$bad.rt" >"$bad.log" 2>&1 || rc=$?
  if [[ $rc -eq 0 ]] || ! grep -qF "cost bound violated for \`app::$name\` (\`cost $kind\`)" "$bad.log"; then
    echo "ERROR: $((exact - 1)) $kind for $name wasn't refused as expected" >&2
    cat "$bad.log" >&2
    exit 1
  fi
done
echo "PASS [2a/5]: each of the six limits, lowered by one, is refused"

sed 's/ensures exact_exit { result ≡ 171 }/ensures exact_exit { result ≡ 172 }/' "$here/src/main.rt" >"$work/bad_exit.rt"
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$here/specs/Lib.antt" \
  --output "$work/bad_exit.contracts" "$work/bad_exit.rt"
rc=0
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/bad_exit.contracts" \
  --antt "Invariants.antt=$here/proofs/Invariants.antt" \
  --antt "Lib.antt=$here/proofs/Lib.antt" \
  --output "$work/bad_exit.theorem" "$work/bad_exit.rt" >"$work/bad_exit.log" 2>&1 || rc=$?
if [[ $rc -eq 0 ]]; then
  echo "ERROR: false postcondition result == 172 was unexpectedly admitted!" >&2
  exit 1
fi
if ! grep -qF 'main-ensures-exact_exit' "$work/bad_exit.log"; then
  echo "ERROR: the false exit was refused for another reason:" >&2
  cat "$work/bad_exit.log" >&2
  exit 1
fi
echo "PASS [2b/5]: false postcondition result == 172 refused by AnTT!"

echo "=== [3/5] Compiling conjunction_77/src/main.rt -> MIR + linked binaries & verifying bit-for-bit match ==="
# `./test` gives the tools. By hand, Nix builds them.
if [[ -z ${MIR_FILTER:-} ]]; then
  DET="$(nix build --no-link --print-out-paths "$root#packages.x86_64-linux.deterministic")/bin/deterministic"
  MIR_FILTER="$(sed -n 's/.*MIR_FILTER=\([^[:space:]]*\).*/\1/p' "$DET" | head -n 1)"
fi
FILTER=$MIR_FILTER
A64_EMIT="${ARM64_EMIT:-$(nix build --no-link --print-out-paths "$root#packages.x86_64-linux.arm64-emit")/bin/arm64-emit}"
X64_EMIT="${X64_EMIT:-$(nix build --no-link --print-out-paths "$root#packages.x86_64-linux.x86_64-emit")/bin/x86_64-emit}"
LLVM_BIN="${LLVM_BIN:-$(nix build --no-link --print-out-paths nixpkgs#llvmPackages.llvm)/bin}"
LLD_BIN="${LLD_BIN:-$(nix build --no-link --print-out-paths nixpkgs#llvmPackages.lld)/bin}"

cp "$here/src/main.rt" "$work/main.rt"
tar --format=ustar --dereference --hard-dereference -cf - -C "$root/rattle/library/core" src -C "$work" main.rt |
  "$FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core > "$work/c77.mir"

"$X64_EMIT" linux < "$work/c77.mir" > "$work/x64.s"
"$LLVM_BIN/llvm-mc" -triple=x86_64-unknown-linux-musl -filetype=obj "$work/x64.s" -o "$work/x64.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/x64.o" -o "$work/x64.elf"

"$A64_EMIT" linux --simd neon < "$work/c77.mir" > "$work/neon.s"
"$LLVM_BIN/llvm-mc" -triple=aarch64-linux-musl -filetype=obj "$work/neon.s" -o "$work/neon.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/neon.o" -o "$work/neon.elf"

"$A64_EMIT" darwin < "$work/c77.mir" > "$work/sme2.s"
"$LLVM_BIN/llvm-mc" -triple=arm64-apple-macos14.0 -filetype=obj "$work/sme2.s" -o "$work/sme2.o"

CONJ_MIR="$work/c77.mir" CONJ_X64="$work/x64.elf" CONJ_NEON="$work/neon.elf" \
  ROOT="$root" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local wit = read_all(os.getenv("ROOT") .. "/lab/validator/src/WitnessConj77.antt")
  local function check_sym(sym, expected)
    local body = assert(wit:match(sym .. "%s*=%s*%[([^%]]*)%]"), "missing " .. sym)
    local got = {}
    for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
    assert(table.concat(got) == expected, sym .. " mismatch vs fresh conjunction_77 build!")
  end
  local mir = read_all(os.getenv("CONJ_MIR"))
  local pos = 1
  local function take(n) pos = pos + n; return mir:sub(pos - n, pos - 1) end
  local function u32() local a,b,c,d = take(4):byte(1,4); return a + 256*(b + 256*(c + 256*d)) end
  local function count() local n = take(1):byte(); return n == 255 and u32() or n end
  local function named() local id = take(8); local nm = take(count()); local body = take(u32()); return id, nm, body end
  take(12); assert(count() == 2)
  local core_n = count(); for _=1,core_n do named() end
  local core_d = count(); for _=1,core_d do named() end
  local app_start = pos
  local app_n = count(); for _=1,app_n do named() end
  assert(count() == 0)
  check_sym("c77_mir_header", mir:sub(1, 13))
  check_sym("c77_mir_app", mir:sub(app_start, pos - 1))
  check_sym("c77_x64_elf", read_all(os.getenv("CONJ_X64")))
  check_sym("c77_neon_elf", read_all(os.getenv("CONJ_NEON")))
  print("PASS [3/5]: Fresh MIR header and app crate, linked x86-64 AVX2 ELF64 (2,280B), and linked ARM64 NEON ELF64 (1,856B) match WitnessConj77.antt BIT-FOR-BIT!")
'

echo "=== [4/5] Nix binary checker with its negative controls ==="
if [[ -n ${VALIDATOR_IS_CHECKED:-} ]]; then
  echo "SKIPPED [4/5]: ./test has already run the validator, as its own check"
else
  nix build --no-link "$root#checks.x86_64-linux.validator"
  echo "PASS [4/5]: the binary checker and its negative controls passed"
fi

echo "=== [5/5] Executing freshly compiled x86-64 AVX2 ELF64 natively on host ==="
exit_code=0
"$work/x64.elf" || exit_code=$?
if [[ $exit_code -ne 171 ]]; then
  echo "ERROR: native x86-64 execution returned $exit_code, expected 171!" >&2
  exit 1
fi
echo "PASS [5/5]: native x86-64 AVX2 ELF64 exited $exit_code (exact match to frontend ensures & 6-profile AnTT proof)!"

if [[ "${1:-}" == "--m4max" ]]; then
  echo "=== [BONUS] Linking & executing freshly compiled Darwin Mach-O FEAT_SME2 MH_EXECUTE on physical Apple M4 Max ==="
  ssh -o BatchMode=yes m4max '
    set -euo pipefail
    cat > /tmp/conj77_replay.o
    clang /tmp/conj77_replay.o -o /tmp/conj77_replay
    rc=0; /tmp/conj77_replay || rc=$?
    echo "M4 Max native exit=$rc"
    test "$rc" -eq 171
  ' < "$work/sme2.o"
  echo "PASS [BONUS]: physical Apple M4 Max FEAT_SME2 linked MH_EXECUTE exited 171!"
fi
