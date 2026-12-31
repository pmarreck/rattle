# shellcheck shell=bash
# Shared arguments for PrintableBinary and the cost experiment.
RATTLE="${RATTLE:-$(command -v rattle || echo "$root/rattle/build/rattle")}"
RF="${RATTLE_LOGIC_RUNFILES:-$root/rattle/bazel-bin/tests/prover/bounded_test.sh.runfiles/_main}"
CHECKED_LOGIC="${RATTLE_CHECKED_LOGIC:-$root/rattle/bazel-bin/bazel/checked_linux_logic}"
LOGIC_HASHES="${RATTLE_LOGIC_HASHES:-$root/rattle/bazel-bin/bazel/linux_logic.hashes}"
CORE_DIR="${RATTLE_CORE_DIR:-$root/rattle/bazel-bin/library/core}"

[[ -x "$RATTLE" ]] || { echo "rattle executable not found at $RATTLE" >&2; exit 1; }
[[ -d "$RF" && -d "$CHECKED_LOGIC" && -f "$LOGIC_HASHES" && -f "$CORE_DIR/core.contracts" ]] || {
  echo "Missing Bazel checked logic artifacts; build //bazel:checked_linux_logic, //library/core and //tests/prover:bounded_test in rattle/ first." >&2
  exit 1
}

LOGIC_ARGS=(
  --checked-logic "$CHECKED_LOGIC"
  --logic-hashes "$LOGIC_HASHES"
  --logic "std=$RF/antt/lib/src"
  --logic "native=$RF/antt/lib/native/src"
  --logic "collections=$RF/antt/port/collections/src"
  --logic "seplogic=$RF/antt/port/seplogic/src"
  --logic "RattleIntegers=$RF/logic/semantics/integers/src"
  --logic "RattleTrees=$RF/logic/semantics/trees/src"
  --logic "RattleIeee=$RF/logic/semantics/ieee/src"
  --logic "RattleLanguage=$RF/logic/semantics/language/src"
  --logic "RattleTypeCheck=$RF/logic/guarantees/typecheck/src"
  --logic "RattleMemory=$RF/logic/semantics/memory/src"
  --logic "RattleDenotation=$RF/logic/semantics/denotation/src"
  --logic "RattleMachine=$RF/logic/semantics/machine/src"
  --logic "RattleGuarantees=$RF/logic/guarantees/src"
  --logic "RattleLinuxInputs=$RF/logic/linux/inputs/src"
  --logic "RattleAssembly=$RF/logic/assembly/src"
  --logic "RattleRoutines=$RF/logic/routines/src"
  --logic "RattleCallTable=$RF/../+call_table+call_table/src"
  --logic "RattleLinux=$RF/logic/linux/calls/src"
  --logic "RattleAssertions=$RF/logic/assertions/src"
  --logic "RattleTriples=$RF/logic/triples/src"
  --logic "RattleOwnership=$RF/logic/ownership/src"
  --logic "RattleSpecs=$RF/logic/specs/src"
  --logic "RattleLinuxSignatures=$RF/logic/linux/signatures/src"
  --logic "RattleDescriptions=$RF/logic/descriptions/src"
  --logic "RattleGenerated=$RF/logic/generated/src"
  --logic "RattleSep=$RF/logic/sep/src"
  --logic "RattleTypes=$RF/logic/types/src"
  --logic "RattleContracts=$RF/logic/contracts/src"
  --logic "RattleStatements=$RF/logic/statements/src"
  --logic "RattleCoroutines=$RF/logic/coroutines/src"
  --logic "RattleTyping=$RF/logic/typing/src"
  --logic "RattleFutures=$RF/logic/futures/src"
  --logic "RattleGlue=$RF/logic/glue/src"
  --logic "reals=$RF/antt/lib/reals/src"
  --logic "RattleFloats=$RF/logic/floats/src"
  --logic "RattleForeign=$RF/logic/foreign/src"
  --logic "RattleSwapping=$RF/logic/swapping/src"
  --logic "text=$RF/antt/lib/native-text/src"
  --logic "RattleChecker=$RF/logic/checker/src"
  --logic "RattleLinuxDescriptors=$RF/logic/linux/descriptors/src"
  --logic "RattleReordering=$RF/logic/reordering/src"
  --logic "RattleLinuxHost=$RF/logic/linux/host/src"
)

# Two independent checks, with their own outputs. Wait for both even
# on a failure so the parent never cleans up under a running child.
run_cost_pair() {
  local first second rc=0
  ( export ANTT_CACHE_DIR="$work/cache-$1" TIMEFORMAT="$1 took %R seconds"; time "$1" ) >"$work/$1.log" 2>&1 &
  first=$!
  ( export ANTT_CACHE_DIR="$work/cache-$2" TIMEFORMAT="$2 took %R seconds"; time "$2" ) >"$work/$2.log" 2>&1 &
  second=$!
  wait "$first" || rc=1
  wait "$second" || rc=1
  cat "$work/$1.log" "$work/$2.log"
  return "$rc"
}
