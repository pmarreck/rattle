module Presets exposing
    ( allPresets
    , buildCostDemoSource
    , defaultPreset
    , findPreset
    )

{-| Verified AnTT source presets and live Cost Monoid generator.
Every preset below has been checked against the real `antt.wasm` binary.
-}

import Model exposing (CostDemo, Preset, PresetId(..))


allPresets : List Preset
allPresets =
    [ costPassPreset
    , costFailPreset
    , boolInvolPreset
    , boundsElimPreset
    ]


defaultPreset : Preset
defaultPreset =
    costPassPreset


findPreset : PresetId -> Preset
findPreset target =
    case target of
        CostPassPreset ->
            costPassPreset

        CostFailPreset ->
            costFailPreset

        BoolInvolPreset ->
            boolInvolPreset

        BoundsElimPreset ->
            boundsElimPreset


costPassPreset : Preset
costPassPreset =
    { id = CostPassPreset
    , slug = "cost-pass"
    , label = "Cost Monoid (N = 7 passes)"
    , expectsPass = True
    , summary = "Sequential Cost composition: steps add (3 + 4 = 7 <= 7), mem_bytes add (4 + 3 = 7), and peak space takes max in both orders (max 4 3 = max 3 4 = 4)."
    , source = """pub data Nat : Type 0 where
  zero : Nat
  succ : Nat → Nat

pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub add : Nat → Nat → Nat
add zero m = m
add (succ n) m = succ (add n m)

pub max : Nat → Nat → Nat
max zero m = m
max (succ n) zero = succ n
max (succ n) (succ m) = succ (max n m)

pub leq : Nat → Nat → Bool
leq zero _ = tt
leq (succ _) zero = ff
leq (succ n) (succ m) = leq n m

pub record Cost : Type 0 where
  pub steps : Nat
  pub mem_bytes : Nat
  pub space : Nat

pub seq_cost : Cost → Cost → Cost
seq_cost a b = record { steps = add a.steps b.steps; mem_bytes = add a.mem_bytes b.mem_bytes; space = max a.space b.space }

pub n3 : Nat
n3 = succ (succ (succ zero))

pub n4 : Nat
n4 = succ n3

pub n7 : Nat
n7 = succ (succ (succ n4))

pub step_a : Cost
step_a = record { steps = n3; mem_bytes = n4; space = n4 }

pub step_b : Cost
step_b = record { steps = n4; mem_bytes = n3; space = n3 }

-- All three Cost dimensions are checked (steps, mem_bytes, and max space in both orders).
-- Zeroing mem_bytes or space, returning a.space blindly, or deleting one `succ` in `n7` all fail!
pub traffic : Id Nat (seq_cost step_a step_b).mem_bytes n7
unfolding seq_cost add step_a step_b n3 n4 n7
traffic = refl

pub peak : Id Nat (seq_cost step_a step_b).space n4
unfolding seq_cost max step_a step_b n3 n4
peak = refl

pub peak_rev : Id Nat (seq_cost step_b step_a).space n4
unfolding seq_cost max step_a step_b n3 n4
peak_rev = refl

pub fits_budget : Id Bool (leq (seq_cost step_a step_b).steps n7) tt
unfolding seq_cost add leq step_a step_b n3 n4 n7
fits_budget = refl
"""
    }


costFailPreset : Preset
costFailPreset =
    { id = CostFailPreset
    , slug = "cost-fail"
    , label = "Off-by-One Budget (N-1 = 6 fails)"
    , expectsPass = False
    , summary = "Negative MFIC control: 3 + 4 = 7 violates budget 6, so AnTT rejects with ff vs tt."
    , source = """pub data Nat : Type 0 where
  zero : Nat
  succ : Nat → Nat

pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub add : Nat → Nat → Nat
add zero m = m
add (succ n) m = succ (add n m)

pub leq : Nat → Nat → Bool
leq zero _ = tt
leq (succ _) zero = ff
leq (succ n) (succ m) = leq n m

pub n3 : Nat
n3 = succ (succ (succ zero))

pub n4 : Nat
n4 = succ n3

pub n6 : Nat
n6 = succ (succ n4)

-- Tight N - 1 = 6 budget MUST fail: AnTT reduces `leq (add n3 n4) n6` to `ff`, not `tt`.
pub too_tight : Id Bool (leq (add n3 n4) n6) tt
unfolding add leq n3 n4 n6
too_tight = refl
"""
    }


boolInvolPreset : Preset
boolInvolPreset =
    { id = BoolInvolPreset
    , slug = "bool-invol"
    , label = "Boolean Involution"
    , expectsPass = True
    , summary = "Exhaustive case split proving `not (not b) == b` for every `Bool` with explicit `unfolding`."
    , source = """pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub not : Bool → Bool
not tt = ff
not ff = tt

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub invol : (b : Bool) → Id Bool (not (not b)) b
unfolding not
invol tt = refl
invol ff = refl
"""
    }


boundsElimPreset : Preset
boundsElimPreset =
    { id = BoundsElimPreset
    , slug = "bounds-elim"
    , label = "SIMD Vector/Tail BCE Proof"
    , expectsPass = True
    , summary = "Real Nat address arithmetic proving checked == unchecked accesses across 4-lane vector chunks (start=2, len=10), scalar tail safety (tail_off=8, rem=2), and OOB trap if a vector chunk overruns the tail."
    , source = """pub data Nat : Type 0 where
  zero : Nat
  succ : Nat → Nat

pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub data Access : Type 0 where
  read_byte : Nat → Access
  trap_oob  : Access

pub add : Nat → Nat → Nat
add zero m = m
add (succ n) m = succ (add n m)

pub lt : Nat → Nat → Bool
lt _ zero = ff
lt zero (succ _) = tt
lt (succ n) (succ m) = lt n m

pub if_access : Bool → Access → Access → Access
if_access tt a _ = a
if_access ff _ b = b

-- Checked access traps when `addr >= buf_len`; unchecked access skips the guard.
pub checked_read : Nat → Nat → Access
checked_read addr buf_len = if_access (lt addr buf_len) (read_byte addr) trap_oob

pub unchecked_read : Nat → Access
unchecked_read addr = read_byte addr

pub lane_addr : Nat → Nat → Nat
lane_addr offset lane = add offset lane

pub n0 : Nat
n0 = zero
pub n1 : Nat
n1 = succ n0
pub n2 : Nat
n2 = succ n1
pub n3 : Nat
n3 = succ n2
pub n4 : Nat
n4 = succ n3
pub n8 : Nat
n8 = add n4 n4
pub buf_len : Nat
buf_len = add n8 n2
pub start_off : Nat
start_off = n2
pub tail_off : Nat
tail_off = n8

-- 1. Full 4-lane chunk at offset 2 in a 10-byte buffer: `2 + 4 <= 10`, so every lane
--    satisfies `checked_read (start_off + lane) buf_len == unchecked_read (start_off + lane)`.
pub data Lane4 : Type 0 where
  l0 : Lane4
  l1 : Lane4
  l2 : Lane4
  l3 : Lane4

pub lane_nat : Lane4 → Nat
lane_nat l0 = n0
lane_nat l1 = n1
lane_nat l2 = n2
lane_nat l3 = n3

pub vec_chunk_bce : (l : Lane4) →
    Id Access (checked_read (lane_addr start_off (lane_nat l)) buf_len)
              (unchecked_read (lane_addr start_off (lane_nat l)))
unfolding checked_read unchecked_read if_access lane_addr lane_nat lt add start_off buf_len n0 n1 n2 n3 n4 n8
vec_chunk_bce l0 = refl
vec_chunk_bce l1 = refl
vec_chunk_bce l2 = refl
vec_chunk_bce l3 = refl

-- 2. Scalar tail at offset 8 (remaining length = 2): lanes 0 and 1 are safe (8 < 10, 9 < 10).
pub tail_lane0_bce :
    Id Access (checked_read (lane_addr tail_off n0) buf_len)
              (unchecked_read (lane_addr tail_off n0))
unfolding checked_read unchecked_read if_access lane_addr lt add tail_off buf_len n0 n1 n2 n3 n4 n8
tail_lane0_bce = refl

pub tail_lane1_bce :
    Id Access (checked_read (lane_addr tail_off n1) buf_len)
              (unchecked_read (lane_addr tail_off n1))
unfolding checked_read unchecked_read if_access lane_addr lt add tail_off buf_len n0 n1 n2 n3 n4 n8
tail_lane1_bce = refl

-- 3. Negative tail boundary: widening the 2-byte tail to a 4-lane vector read hits addr = 10 >= 10 and TRAPS!
--    Try changing `trap_oob` below to `unchecked_read (lane_addr tail_off n2)` to watch AnTT reject it.
pub tail_vector_overrun_traps :
    Id Access (checked_read (lane_addr tail_off n2) buf_len) trap_oob
unfolding checked_read if_access lane_addr lt add tail_off buf_len n0 n1 n2 n3 n4 n8
tail_vector_overrun_traps = refl
"""
    }


natTerm : Int -> String
natTerm n =
    let
        clamped : Int
        clamped =
            clamp 0 24 n

        wrap : Int -> String
        wrap k =
            if k <= 0 then
                "zero"

            else
                "succ (" ++ wrap (k - 1) ++ ")"
    in
    wrap clamped


buildCostDemoSource : CostDemo -> String
buildCostDemoSource demo =
    let
        aTerm : String
        aTerm =
            natTerm demo.stepA

        bTerm : String
        bTerm =
            natTerm demo.stepB

        budgetTerm : String
        budgetTerm =
            natTerm demo.budget

        total : Int
        total =
            demo.stepA + demo.stepB

        verdictComment : String
        verdictComment =
            if total <= demo.budget then
                "-- Expect PASS: " ++ String.fromInt demo.stepA ++ " + " ++ String.fromInt demo.stepB ++ " = " ++ String.fromInt total ++ " <= " ++ String.fromInt demo.budget

            else
                "-- Expect REJECT: " ++ String.fromInt demo.stepA ++ " + " ++ String.fromInt demo.stepB ++ " = " ++ String.fromInt total ++ " > " ++ String.fromInt demo.budget
    in
    String.join "\n"
        [ "pub data Nat : Type 0 where"
        , "  zero : Nat"
        , "  succ : Nat → Nat"
        , ""
        , "pub data Bool : Type 0 where"
        , "  tt : Bool"
        , "  ff : Bool"
        , ""
        , "pub data Id (A : Type 0) (x : A) : A → Type 0 where"
        , "  refl : Id A x x"
        , ""
        , "pub add : Nat → Nat → Nat"
        , "add zero m = m"
        , "add (succ n) m = succ (add n m)"
        , ""
        , "pub leq : Nat → Nat → Bool"
        , "leq zero _ = tt"
        , "leq (succ _) zero = ff"
        , "leq (succ n) (succ m) = leq n m"
        , ""
        , "pub step_a : Nat"
        , "step_a = " ++ aTerm
        , ""
        , "pub step_b : Nat"
        , "step_b = " ++ bTerm
        , ""
        , "pub declared_budget : Nat"
        , "declared_budget = " ++ budgetTerm
        , ""
        , verdictComment
        , "pub cost_check : Id Bool (leq (add step_a step_b) declared_budget) tt"
        , "unfolding add leq step_a step_b declared_budget"
        , "cost_check = refl"
        , ""
        ]
