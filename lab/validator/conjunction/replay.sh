#!/usr/bin/env bash
# Single-Command Replay of the 64-Byte Program
# on ONE single Rattle source file (`lab/validator/conjunction/src/main.rt`):
#
#   Step 1. Frontend `#![total]` + `#![bounded]` + functional `ensures { result ≡ 73 }`
#           `rattle contracts` + `rattle theorem` prove source theorems and check cost limits.
#   Step 2. Frontend MFIC tight `N-1` negative control (`cost mem_bytes { 259 }` and the false
#           `ensures { result ≡ 74 }` have to fail).
#   Step 3. Compiles `conjunction/src/main.rt` through `filter mir` -> `x86_64-emit` &
#           `arm64-emit` -> `llvm-mc` & `ld.lld` and asserts BIT-FOR-BIT EQUALITY of:
#             * Linked x86-64 Linux AVX2 ELF64 (`simd_x64.elf`, 1,952B)
#             * Linked ARM64 Linux NEON ELF64 (`simd_neon.elf`, 1,616B)
#             * Darwin Mach-O 64-bit Apple M4 Max FEAT_SME2 (`simd_sme2.o`, 1,824B)
#           against the bytes in `lab/validator/src/Witness{Neon,Sme2,X64}.antt`.
#   Step 4. Nix binary checker with its negative controls.
#   Step 5. Executes the freshly linked x86-64 Linux AVX2 ELF64 natively on this host
#           (asserting exit = 73) and optionally links/runs Darwin Mach-O on `--m4max`.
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

echo "=== [1/5] Proving frontend #![total] + #![bounded] + functional ensures on conjunction/src/main.rt ==="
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
echo "PASS [1/5]: #![total] and ensures { result == 73 } proved, and the #![bounded] cost limits checked"

echo "=== [2/5] Frontend MFIC negative controls (tight mem_bytes N-1 = 259 & false exit 74) ==="
sed 's/cost mem_bytes { 260 }/cost mem_bytes { 259 }/' "$here/src/main.rt" >"$work/bad_mem.rt"
"$RATTLE" contracts "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --antt "Lib.antt=$here/specs/Lib.antt" \
  --output "$work/bad_mem.contracts" "$work/bad_mem.rt"
rc=0
"$RATTLE" theorem "${LOGIC_ARGS[@]}" --untracked --threads 8 \
  --crate-name app --library-crates core \
  --interface "$CORE_DIR/core.rti" --contracts "$CORE_DIR/core.contracts" \
  --contracts "$work/bad_mem.contracts" \
  --antt "Invariants.antt=$here/proofs/Invariants.antt" \
  --antt "Lib.antt=$here/proofs/Lib.antt" \
  --output "$work/bad_mem.theorem" "$work/bad_mem.rt" >"$work/bad_mem.log" 2>&1 || rc=$?
if [[ $rc -eq 0 ]] || ! grep -qF 'cost bound violated for `app::main` (`cost mem_bytes`)' "$work/bad_mem.log"; then
  echo "ERROR: tight N-1 mem_bytes=259 control did not fail as expected!" >&2
  cat "$work/bad_mem.log" >&2
  exit 1
fi
echo "PASS [2a/5]: tight N-1 mem_bytes=259 refused by AnTT!"

sed 's/ensures exact_exit { result ≡ 73 }/ensures exact_exit { result ≡ 74 }/' "$here/src/main.rt" >"$work/bad_exit.rt"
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
  echo "ERROR: false postcondition result == 74 was unexpectedly admitted!" >&2
  exit 1
fi
if ! grep -qF 'main-ensures-exact_exit' "$work/bad_exit.log"; then
  echo "ERROR: the false exit was refused for another reason:" >&2
  cat "$work/bad_exit.log" >&2
  exit 1
fi
echo "PASS [2b/5]: false postcondition result == 74 refused by AnTT!"

echo "=== [3/5] Compiling conjunction/src/main.rt -> MIR + 3 target binaries & verifying bit-for-bit equality ==="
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
  "$FILTER" mir --library-crates core core=src/lib.rt app=main.rt,core > "$work/conj.mir"

"$X64_EMIT" linux < "$work/conj.mir" > "$work/conj_x64.s"
"$LLVM_BIN/llvm-mc" -triple=x86_64-unknown-linux-musl -filetype=obj "$work/conj_x64.s" -o "$work/conj_x64.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/conj_x64.o" -o "$work/conj_x64.elf"

"$A64_EMIT" linux --simd neon < "$work/conj.mir" > "$work/conj_neon.s"
"$LLVM_BIN/llvm-mc" -triple=aarch64-linux-musl -filetype=obj "$work/conj_neon.s" -o "$work/conj_neon.o"
"$LLD_BIN/ld.lld" -static -z noexecstack -e _start "$work/conj_neon.o" -o "$work/conj_neon.elf"

"$A64_EMIT" darwin < "$work/conj.mir" > "$work/conj_sme2.s"
"$LLVM_BIN/llvm-mc" -triple=arm64-apple-macos14.0 -filetype=obj "$work/conj_sme2.s" -o "$work/conj_sme2.o"

CONJ_MIR="$work/conj.mir" CONJ_X64="$work/conj_x64.elf" CONJ_NEON="$work/conj_neon.elf" CONJ_SME2="$work/conj_sme2.o" \
  ROOT="$root" luajit -e '
  local function read_all(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local function check_sym(wit_path, sym, expected)
    local wit = read_all(wit_path)
    local body = assert(wit:match(sym .. "%s*=%s*%[([^%]]*)%]"), "missing " .. sym)
    local got = {}
    for num in body:gmatch("%d+") do got[#got + 1] = string.char(tonumber(num)) end
    assert(table.concat(got) == expected, sym .. " mismatch vs fresh conjunction build!")
  end
  local R = os.getenv("ROOT")
  check_sym(R .. "/lab/validator/src/WitnessX64.antt", "x64_simd_elf", read_all(os.getenv("CONJ_X64")))
  check_sym(R .. "/lab/validator/src/WitnessNeon.antt", "neon_elf", read_all(os.getenv("CONJ_NEON")))
  check_sym(R .. "/lab/validator/src/WitnessSme2.antt", "sme2_macho", read_all(os.getenv("CONJ_SME2")))
  print("PASS [3/5]: ALL 3 freshly compiled binaries (x86-64 AVX2 ELF64, ARM64 NEON ELF64, Darwin Mach-O FEAT_SME2) match lab/validator/ witnesses BIT-FOR-BIT!")
'

echo "=== [4/5] Checking offline Nix 6-profile AnTT binary translation validator ==="
if [[ -n ${VALIDATOR_IS_CHECKED:-} ]]; then
  echo "SKIPPED [4/5]: ./test has already run the validator, as its own check"
else
  nix build --no-link "$root#checks.x86_64-linux.validator"
  echo "PASS [4/5]: the validator and its negative controls passed"
fi

echo "=== [5/5] Executing freshly compiled x86-64 AVX2 ELF64 natively on host ==="
exit_code=0
"$work/conj_x64.elf" || exit_code=$?
if [[ $exit_code -ne 73 ]]; then
  echo "ERROR: native x86-64 execution returned $exit_code, expected 73!" >&2
  exit 1
fi
echo "PASS [5/5]: native x86-64 AVX2 ELF64 exited $exit_code (exact match to frontend ensures & 6-profile AnTT binary proof)!"

if [[ "${1:-}" == "--m4max" ]]; then
  echo "=== [BONUS] Linking & executing freshly compiled Darwin Mach-O FEAT_SME2 binary on physical Apple M4 Max ==="
  m4_rc=0
  ssh -o BatchMode=yes m4max '
    set -euo pipefail
    w=$(mktemp -d); trap "rm -rf -- \"$w\"" EXIT
    cat > "$w/conj_sme2.o"
    clang "$w/conj_sme2.o" -o "$w/conj_sme2"
    rc=0; "$w/conj_sme2" || rc=$?
    echo "M4 Max native exit=$rc"
    test "$rc" -eq 73
  ' < "$work/conj_sme2.o" || m4_rc=$?
  if [[ $m4_rc -ne 0 ]]; then exit "$m4_rc"; fi
  echo "PASS [BONUS]: physical Apple M4 Max FEAT_SME2 linked Mach-O exited 73!"
fi
