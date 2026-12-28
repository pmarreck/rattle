# Address ranges belong to the target

Rattle programs should be able to use every address their target and
execution environment make available to them. A program's choice of
target must determine which address rules the compiler and its proofs
use. A configuration switch alone cannot make an address valid.

## Where the current limits come from

* [MIR target](../../../rattle/logic/semantics/language/src/Target.antt#L45-L70)
  gives x86-64 eight-byte words and an address space of `256 ^ 8`.
  That counts possible pointer values. It says nothing about which
  bytes a process can read, write or execute.
* The native x86-64 [code model](../../../rattle/compiler/backend/x86/assembler/specs/Loaded.antt#L26-L31)
  and [control transfers](../../../rattle/compiler/backend/x86/inst/specs/Exec.antt#L50-L51)
  use `address < 2 ^ 47`. The [linker](../../../rattle/compiler/backend/link/specs/Placement.antt#L50-L56)
  also accounts for a page at each end. The [bootstrap proof](../../../rattle/bootstrap/proof/src/Machine/X64/Steps.antt#L85-L93)
  derives a low-address bound on readable bytes from its memory model.
* The [table format](../../../rattle/compiler/backend/abi/tables/recipes/src/format.rt#L12-L17)
  stores depth in the high 16 bits of a head. The [model](../../../rattle/compiler/backend/abi/tables/model/src/Format.antt#L24-L33)
  uses `2 ^ 48` as the unit of depth. A recipe address that needs bit
  48 would overlap that field. This restriction concerns particular
  runtime records. Ordinary user pointers need their own rules.

## How to tell when the work is done

1. Separate word arithmetic, address ranges allowed by the target,
   actual mappings and their permissions. Express validity over a
   whole byte range. Check for wraparound and holes, even if both
   endpoints are valid. Keep architecture-specific rules separate.
2. Start with the [stack subtraction proof](../../../lab/stack/src/Call.antt#L18-L23).
   Prove which bounds the subtraction and signed comparison actually
   need. Have the current target supply those facts. Carry the same
   distinction through executable placement, startup, allocation,
   stack growth, external calls and the native machine proofs.
3. Prove that every packed address fits and round-trips. Either keep
   only the relevant runtime objects in a proved placement range or
   change their representation. Never drop high bits to force a fit.
4. Bind the selected rules to the build, proof artifacts and linked
   verdict. Reject incompatible combinations and unsupported targets.
   State any remaining loader or host requirements with the result.
5. Reproduce the existing x86-64 result. Prove a second configuration
   that admits a mapped address above the old cutoff. Test boundaries
   around `2 ^ 47`, `2 ^ 48` and the end of a word, including a range
   crossing a hole, a missing permission and a packed address that
   cannot fit. Report model proofs and hardware runs separately.
