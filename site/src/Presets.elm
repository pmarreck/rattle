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
    , summary = "Sequential Cost composition: steps add (3 + 4 = 7 <= 7), mem_bytes add, peak space takes max."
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

-- Tight N = 7 budget passes. Delete one `succ` in `n7` and re-run to watch AnTT reject it!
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
    , label = "SIMD Lane Bounds Proof"
    , expectsPass = True
    , summary = "Proves every 4-lane vector index is statically in bounds so runtime bounds checks vanish."
    , source = """pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub data Lane4 : Type 0 where
  l0 : Lane4
  l1 : Lane4
  l2 : Lane4
  l3 : Lane4

pub in_bounds : Lane4 → Bool
in_bounds l0 = tt
in_bounds l1 = tt
in_bounds l2 = tt
in_bounds l3 = tt

-- Every 4-lane SIMD offset is proven in-bounds at compile time: runtime check erased.
pub all_lanes_safe : (i : Lane4) → Id Bool (in_bounds i) tt
unfolding in_bounds
all_lanes_safe l0 = refl
all_lanes_safe l1 = refl
all_lanes_safe l2 = refl
all_lanes_safe l3 = refl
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
