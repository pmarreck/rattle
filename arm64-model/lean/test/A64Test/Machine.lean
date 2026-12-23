-- Copyright 2026 Peter Marreck / Mecha LLC
-- SPDX-License-Identifier: AGPL-3.0-only
import A64.Machine

/-!
Kernel-checked (`by decide`) positive and negative hardening controls for `A64.Machine`:
- Unmapped `LDR` and `LDRB` fault explicitly (NEVER silently return `0`).
- Unaligned `SP` (`sp % 16 != 0`) faults on `STP`, `LDP`, and `LDR [sp, #off]`.
- Any access to Darwin platform register `x18` faults immediately.
- Positive frame prologue/epilogue (`stpPre`/`ldpPost`), saved `x29`/`x30` preservation,
  signed/unsigned `CMP`/`CSET`, and byte-buffer `fill_and_xor` loop agree with AnTT & M4 Max!
-/

namespace A64Test

open A64

private def isFault : RunResult → Bool
  | .fault _ => true
  | _ => false

private def isOutOfFuel : RunResult → Bool
  | .outOfFuel _ => true
  | _ => false

private def okReg (r : Reg) : RunResult → Option UInt64
  | .ok st => some (st.getReg r)
  | _ => none

private def okByte (addr : Nat) : RunResult → Option UInt8
  | .ok st => st.mem.readByte addr
  | _ => none

-- Negative control 1: unmapped 64-bit `LDR` MUST fault (not silently return 0!).
theorem unmapped_ldr_faults :
    isFault (run 10 #[.movz x9 8192, .ldr x0 x9 0, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4160)) = true := by
  decide

-- Negative control 2: unmapped byte `LDRB` MUST fault (not silently return 0!).
theorem unmapped_ldrb_faults :
    isFault (run 10 #[.movz x9 4160, .ldrb x0 x9, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4160)) = true := by
  decide

-- Negative control 3: unaligned 16-byte SP MUST fault on `STP` and `LDR [sp]`.
theorem unaligned_sp_stp_faults :
    isFault (run 10 #[.stpPre x29 x30 32, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4152)) = true := by
  decide

theorem unaligned_sp_ldr_faults :
    isFault (run 10 #[.ldrSp x0 0, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4152)) = true := by
  decide

-- Negative control 4: Darwin platform register `x18` MUST fault immediately.
theorem x18_access_faults :
    isFault (run 10 #[.movz x18 7, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4160)) = true := by
  decide

-- Negative control 5: tight fuel exhaustion reports `outOfFuel`, never silent truncation.
theorem fuel_exhaustion_reported :
    isOutOfFuel (run 1 #[.movz x0 1, .movz x1 2, .ret]
      (State.init [{ lo := 4096, hi := 4160 }] 4160)) = true := by
  decide

-- Positive control 1: signed vs unsigned CMP/CSET distinguishes -1 (< 0 signed, > 0 unsigned).
private def cmpProg : Array Inst :=
  #[ .movz x9 0, .subImm x9 x9 1, .movz x10 0,
     .cmp x9 x10, .cset x0 .lt, .cset x1 .lo, .ret ]

theorem signed_vs_unsigned_cmp :
    okReg x0 (run 20 cmpProg (State.init [] 4096)) = some 1 ∧
    okReg x1 (run 20 cmpProg (State.init [] 4096)) = some 0 := by
  decide

-- Positive control 2 (P1-5): full `STP/LDP` frame + exact 16-byte canonical `fill_and_xor`
-- kernel matching `Arm64Codegen.MemExamples.filled` and `SingleFrame.a64_single_frame_exact`:
--   `buf[i] = (i * 3 + 7) % 256` for `i ∈ 0..16` ->
--   `[7, 10, 13, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52]`,
--   `x0 = xor_{i=0..15} buf[i] = 32`, `buf[15] = 52`, and caller's saved `x29`/`x30` restored!
private def fillAndXor16Prog : Array Inst :=
  #[ .stpPre x29 x30 32,     -- 0: allocate 32-byte frame at [4128, 4160), save x29/x30 at [4128, 4144)
     .movFpSp,               -- 1: x29 = 4128
     .movz x9 4144,          -- 2: buf_base = 4144 ([4144, 4160), 16 bytes)
     .movz x10 0,            -- 3: i = 0
     .movz x8 16,            -- 4: limit = 16 (identical to AnTT `fill_and_xor_stmt`!)
     -- fill loop (pc 5..14): buf[i] = (i * 3 + 7) & 0xff
     .cmp x10 x8,            -- 5
     .bCond .hs 15,          -- 6
     .movz x1 3,             -- 7
     .mul x1 x10 x1,         -- 8
     .addImm x1 x1 7,        -- 9
     .andImm x1 x1 0xFF,     -- 10
     .add x11 x9 x10,        -- 11
     .strb x1 x11,           -- 12
     .addImm x10 x10 1,      -- 13
     .b 5,                   -- 14
     -- xor loop (pc 15..23): x0 = xor_{i=0..15} buf[i]
     .movz x0 0,             -- 15: acc = 0
     .movz x10 0,            -- 16: i = 0
     .cmp x10 x8,            -- 17
     .bCond .hs 24,          -- 18
     .add x11 x9 x10,        -- 19
     .ldrb x1 x11,           -- 20
     .eor x0 x0 x1,          -- 21
     .addImm x10 x10 1,      -- 22
     .b 17,                  -- 23
     .ldpPost x29 x30 32,    -- 24: restore caller x29/x30 and sp
     .ret ]                  -- 25

private def fillInit16 : State :=
  ((State.init [{ lo := 4128, hi := 4160 }] 4160).setReg x29 0x11223344).setReg x30 0x55667788

private def readBuf16 (base : Nat) : RunResult → Option (List UInt8)
  | .ok st =>
      let rec go (i : Nat) (rem : Nat) : Option (List UInt8) :=
        match rem with
        | 0 => some []
        | n + 1 => do
            let b ← st.mem.readByte (base + i)
            let rest ← go (i + 1) n
            pure (b :: rest)
      go 0 16
  | _ => none

set_option maxRecDepth 8192 in
theorem fill_and_xor_agrees_with_antt :
    (let r := run 350 fillAndXor16Prog fillInit16
     (okReg x0 r, readBuf16 4144 r, okReg x29 r, okReg x30 r)) =
    (some 32,
     some [7, 10, 13, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52],
     some 0x11223344,
     some 0x55667788) := by
  decide

end A64Test
