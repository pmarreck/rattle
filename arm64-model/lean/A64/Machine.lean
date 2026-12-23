-- Copyright 2026 Peter Marreck / Mecha LLC
-- SPDX-License-Identifier: AGPL-3.0-only

/-!
# Hardened AArch64 Reference Machine Model (Lean 4.33.1)

Total, fuel-bounded, zero-dependency AArch64 reference semantics designed as an
independent audit oracle alongside `Arm64Codegen` (AnTT).

Hardening properties enforced structurally by the step function:
1. **Fail-closed unmapped memory**: every byte load/store (`LDR`, `STR`, `LDRB`,
   `STRB`, `STP`, `LDP`) looks up exact mapped ranges and returns `StepResult.fault`
   on any unmapped byte — NEVER silently returning `0` on unmapped reads.
2. **Strict 16-byte `SP` alignment**: every `SP`-addressed instruction (`stpPre`,
   `ldpPost`, `ldrSp`, `strSp`) requires `sp % 16 == 0` and faults otherwise.
3. **Darwin `x18` platform register prohibition**: any instruction naming `x18`
   as source or destination faults immediately (`StepResult.fault`).
-/

namespace A64

/-- Architectural general-purpose registers `x0..x30` (31 registers; `sp` is separate). -/
abbrev Reg := Fin 31

def x0 : Reg := ⟨0, by decide⟩
def x1 : Reg := ⟨1, by decide⟩
def x2 : Reg := ⟨2, by decide⟩
def x8 : Reg := ⟨8, by decide⟩
def x9 : Reg := ⟨9, by decide⟩
def x10 : Reg := ⟨10, by decide⟩
def x11 : Reg := ⟨11, by decide⟩
def x18 : Reg := ⟨18, by decide⟩
def x29 : Reg := ⟨29, by decide⟩
def x30 : Reg := ⟨30, by decide⟩

/-- AArch64 condition codes. -/
inductive Cond where
  | eq | ne | lo | hs | ls | hi | lt | ge | le | gt
  deriving DecidableEq, Repr

/-- Shift halfword selector for `MOVK`. -/
inductive Half where
  | lsl16 | lsl32 | lsl48
  deriving DecidableEq, Repr

def Half.shift : Half → Nat
  | .lsl16 => 16
  | .lsl32 => 32
  | .lsl48 => 48

/-- Processor condition flags `NZCV`. -/
structure NZCV where
  n : Bool := false
  z : Bool := false
  c : Bool := false
  v : Bool := false
  deriving DecidableEq, Repr

/-- Half-open mapped byte interval `[lo, hi)`. -/
structure MemRegion where
  lo : Nat
  hi : Nat
  deriving DecidableEq, Repr

/-- Mapped sparse byte memory: reads outside `regions` ALWAYS return `none` (fault). -/
structure ByteMem where
  regions : List MemRegion
  bytes : List (Nat × UInt8)
  deriving Repr

def ByteMem.isMapped (m : ByteMem) (addr : Nat) : Bool :=
  m.regions.any fun r => r.lo ≤ addr && addr < r.hi

def ByteMem.readByte (m : ByteMem) (addr : Nat) : Option UInt8 :=
  if !m.isMapped addr then
    none
  else
    match m.bytes.find? (fun kv => kv.1 == addr) with
    | some (_, b) => some b
    | none => some 0

def ByteMem.writeByte (m : ByteMem) (addr : Nat) (b : UInt8) : Option ByteMem :=
  if !m.isMapped addr then
    none
  else
    let rest := m.bytes.filter (fun kv => kv.1 != addr)
    some { m with bytes := (addr, b) :: rest }

def ByteMem.readU64LE (m : ByteMem) (addr : Nat) : Option UInt64 :=
  go 8 0 0
where
  go : Nat → Nat → Nat → Option UInt64
    | 0, _, acc => some (UInt64.ofNat acc)
    | rem + 1, i, acc =>
      match m.readByte (addr + i) with
      | none => none
      | some b => go rem (i + 1) (acc ||| (b.toNat <<< (i * 8)))

def ByteMem.writeU64LE (m : ByteMem) (addr : Nat) (v : UInt64) : Option ByteMem :=
  go 8 0 m
where
  go : Nat → Nat → ByteMem → Option ByteMem
    | 0, _, cur => some cur
    | rem + 1, i, cur =>
      let b : UInt8 := UInt8.ofNat ((v.toNat >>> (i * 8)) &&& 0xFF)
      match cur.writeByte (addr + i) b with
      | none => none
      | some nxt => go rem (i + 1) nxt

/-- Structured AArch64 instruction subset matching `Arm64Codegen` & `lab/backend/arm64`. -/
inductive Inst where
  | movz (dst : Reg) (imm : UInt16)
  | movk (dst : Reg) (imm : UInt16) (h : Half)
  | mov (dst src : Reg)
  | mvn (dst src : Reg)
  | add (dst a b : Reg)
  | sub (dst a b : Reg)
  | mul (dst a b : Reg)
  | and (dst a b : Reg)
  | orr (dst a b : Reg)
  | eor (dst a b : Reg)
  | lsl (dst a b : Reg)
  | lsr (dst a b : Reg)
  | addImm (dst src : Reg) (imm : Nat)
  | subImm (dst src : Reg) (imm : Nat)
  | andImm (dst src : Reg) (mask : UInt64)
  | cmp (a b : Reg)
  | cset (dst : Reg) (cc : Cond)
  | ldrb (dst base : Reg)
  | strb (src base : Reg)
  | ldr (dst base : Reg) (off : Nat)
  | str (src base : Reg) (off : Nat)
  | ldrSp (dst : Reg) (off : Nat)
  | strSp (src : Reg) (off : Nat)
  | stpPre (r1 r2 : Reg) (frameBytes : Nat)
  | ldpPost (r1 r2 : Reg) (frameBytes : Nat)
  | movFpSp
  | b (target : Nat)
  | bCond (cc : Cond) (target : Nat)
  | cbz (r : Reg) (target : Nat)
  | cbnz (r : Reg) (target : Nat)
  | ret
  deriving DecidableEq, Repr

/-- Returns `true` if `inst` touches the forbidden Darwin platform register `x18`. -/
def Inst.usesX18 : Inst → Bool
  | .movz d _ => d == x18
  | .movk d _ _ => d == x18
  | .mov d s | .mvn d s | .addImm d s _ | .subImm d s _ | .andImm d s _
  | .ldrb d s | .strb d s | .ldr d s _ | .str d s _ => d == x18 || s == x18
  | .add d lhs rhs | .sub d lhs rhs | .mul d lhs rhs | .and d lhs rhs | .orr d lhs rhs
  | .eor d lhs rhs | .lsl d lhs rhs | .lsr d lhs rhs => d == x18 || lhs == x18 || rhs == x18
  | .cmp lhs rhs | .stpPre lhs rhs _ | .ldpPost lhs rhs _ => lhs == x18 || rhs == x18
  | .cset d _ | .ldrSp d _ | .strSp d _ | .cbz d _ | .cbnz d _ => d == x18
  | .movFpSp | .b _ | .bCond _ _ | .ret => false

structure State where
  regs : Array UInt64
  sp : UInt64
  pc : Nat
  flags : NZCV
  mem : ByteMem
  instsRetired : Nat := 0
  memBytes : Nat := 0
  deriving Repr

def State.init (regions : List MemRegion) (sp : UInt64) : State :=
  { regs := Array.replicate 31 0
    sp := sp
    pc := 0
    flags := {}
    mem := { regions := regions, bytes := [] }
    instsRetired := 0
    memBytes := 0 }

def State.getReg (s : State) (r : Reg) : UInt64 :=
  s.regs.getD r.val 0

def State.setReg (s : State) (r : Reg) (v : UInt64) : State :=
  { s with regs := s.regs.setIfInBounds r.val v }

def sign64 (v : UInt64) : Bool :=
  (v.toNat >>> 63) == 1

def cmpFlags (a b : UInt64) : NZCV :=
  let r := a - b
  { n := sign64 r
    z := r == 0
    c := b ≤ a
    v := (sign64 a != sign64 b) && (sign64 r != sign64 a) }

def Cond.holds (cc : Cond) (f : NZCV) : Bool :=
  match cc with
  | .eq => f.z
  | .ne => !f.z
  | .lo => !f.c
  | .hs => f.c
  | .ls => !f.c || f.z
  | .hi => f.c && !f.z
  | .lt => f.n != f.v
  | .ge => f.n == f.v
  | .le => f.z || (f.n != f.v)
  | .gt => !f.z && (f.n == f.v)

def insertHalf (old : UInt64) (imm : UInt16) (h : Half) : UInt64 :=
  let sh := h.shift
  let mask : Nat := 0xFFFF <<< sh
  let cleared := old.toNat &&& (0xFFFFFFFFFFFFFFFF ^^^ mask)
  UInt64.ofNat (cleared ||| (imm.toNat <<< sh))

inductive StepResult where
  | stepped (st : State)
  | halted (st : State)
  | fault (msg : String)
  deriving Repr

inductive RunResult where
  | ok (st : State)
  | fault (msg : String)
  | outOfFuel (st : State)
  deriving Repr

def step (prog : Array Inst) (s : State) : StepResult :=
  match prog[s.pc]? with
  | none => .fault "pc out of program bounds"
  | some inst =>
    if inst.usesX18 then
      .fault "x18 platform register forbidden"
    else
      let nextPc := s.pc + 1
      let bump (s' : State) : StepResult :=
        .stepped { s' with pc := nextPc, instsRetired := s.instsRetired + 1 }
      match inst with
      | .movz d imm => bump (s.setReg d (UInt64.ofNat imm.toNat))
      | .movk d imm h => bump (s.setReg d (insertHalf (s.getReg d) imm h))
      | .mov d src => bump (s.setReg d (s.getReg src))
      | .mvn d src => bump (s.setReg d (~~~ (s.getReg src)))
      | .add d lhs rhs => bump (s.setReg d (s.getReg lhs + s.getReg rhs))
      | .sub d lhs rhs => bump (s.setReg d (s.getReg lhs - s.getReg rhs))
      | .mul d lhs rhs => bump (s.setReg d (s.getReg lhs * s.getReg rhs))
      | .and d lhs rhs => bump (s.setReg d (s.getReg lhs &&& s.getReg rhs))
      | .orr d lhs rhs => bump (s.setReg d (s.getReg lhs ||| s.getReg rhs))
      | .eor d lhs rhs => bump (s.setReg d (s.getReg lhs ^^^ s.getReg rhs))
      | .lsl d lhs rhs =>
        let sh := UInt64.ofNat (s.getReg rhs).toNat % 64
        bump (s.setReg d (s.getReg lhs <<< sh))
      | .lsr d lhs rhs =>
        let sh := UInt64.ofNat (s.getReg rhs).toNat % 64
        bump (s.setReg d (s.getReg lhs >>> sh))
      | .addImm d src imm => bump (s.setReg d (s.getReg src + UInt64.ofNat imm))
      | .subImm d src imm => bump (s.setReg d (s.getReg src - UInt64.ofNat imm))
      | .andImm d src mask => bump (s.setReg d (s.getReg src &&& mask))
      | .cmp lhs rhs => bump { s with flags := cmpFlags (s.getReg lhs) (s.getReg rhs) }
      | .cset d cc => bump (s.setReg d (if cc.holds s.flags then 1 else 0))
      | .ldrb d base =>
        match s.mem.readByte (s.getReg base).toNat with
        | none => .fault "unmapped ldrb"
        | some b =>
          .stepped { s.setReg d (UInt64.ofNat b.toNat) with
            pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 1 }
      | .strb src base =>
        let byte : UInt8 := UInt8.ofNat ((s.getReg src).toNat &&& 0xFF)
        match s.mem.writeByte (s.getReg base).toNat byte with
        | none => .fault "unmapped strb"
        | some m' =>
          .stepped { s with
            mem := m', pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 1 }
      | .ldr d base off =>
        let addr := (s.getReg base).toNat + off
        match s.mem.readU64LE addr with
        | none => .fault "unmapped ldr"
        | some v =>
          .stepped { s.setReg d v with
            pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 8 }
      | .str src base off =>
        let addr := (s.getReg base).toNat + off
        match s.mem.writeU64LE addr (s.getReg src) with
        | none => .fault "unmapped str"
        | some m' =>
          .stepped { s with
            mem := m', pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 8 }
      | .ldrSp d off =>
        if s.sp.toNat % 16 != 0 then
          .fault "unaligned sp on ldr"
        else
          match s.mem.readU64LE (s.sp.toNat + off) with
          | none => .fault "unmapped sp ldr"
          | some v =>
            .stepped { s.setReg d v with
              pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 8 }
      | .strSp src off =>
        if s.sp.toNat % 16 != 0 then
          .fault "unaligned sp on str"
        else
          match s.mem.writeU64LE (s.sp.toNat + off) (s.getReg src) with
          | none => .fault "unmapped sp str"
          | some m' =>
            .stepped { s with
              mem := m', pc := nextPc, instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 8 }
      | .stpPre r1 r2 frameBytes =>
        if s.sp.toNat % 16 != 0 || frameBytes % 16 != 0 then
          .fault "unaligned sp on stp"
        else if frameBytes > s.sp.toNat then
          .fault "sp underflow on stp"
        else
          let newSp := s.sp - UInt64.ofNat frameBytes
          match s.mem.writeU64LE newSp.toNat (s.getReg r1) with
          | none => .fault "unmapped stp first slot"
          | some m1 =>
            match m1.writeU64LE (newSp.toNat + 8) (s.getReg r2) with
            | none => .fault "unmapped stp second slot"
            | some m2 =>
              .stepped { s with
                sp := newSp, mem := m2, pc := nextPc,
                instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 16 }
      | .ldpPost r1 r2 frameBytes =>
        if s.sp.toNat % 16 != 0 || frameBytes % 16 != 0 then
          .fault "unaligned sp on ldp"
        else
          match s.mem.readU64LE s.sp.toNat, s.mem.readU64LE (s.sp.toNat + 8) with
          | some v1, some v2 =>
            let s1 := (s.setReg r1 v1).setReg r2 v2
            .stepped { s1 with
              sp := s.sp + UInt64.ofNat frameBytes, pc := nextPc,
              instsRetired := s.instsRetired + 1, memBytes := s.memBytes + 16 }
          | _, _ => .fault "unmapped ldp"
      | .movFpSp => bump (s.setReg x29 s.sp)
      | .b target => .stepped { s with pc := target, instsRetired := s.instsRetired + 1 }
      | .bCond cc target =>
        let pc' := if cc.holds s.flags then target else nextPc
        .stepped { s with pc := pc', instsRetired := s.instsRetired + 1 }
      | .cbz r target =>
        let pc' := if s.getReg r == 0 then target else nextPc
        .stepped { s with pc := pc', instsRetired := s.instsRetired + 1 }
      | .cbnz r target =>
        let pc' := if s.getReg r != 0 then target else nextPc
        .stepped { s with pc := pc', instsRetired := s.instsRetired + 1 }
      | .ret => .halted { s with instsRetired := s.instsRetired + 1 }

/-- Total fuel-bounded execution. -/
def run (fuel : Nat) (prog : Array Inst) (s : State) : RunResult :=
  match fuel with
  | 0 => .outOfFuel s
  | f + 1 =>
    match step prog s with
    | .stepped s' => run f prog s'
    | .halted s' => .ok s'
    | .fault msg => .fault msg

end A64
