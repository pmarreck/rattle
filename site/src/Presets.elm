module Presets exposing
    ( allPresets
    , buildCostDemoSource
    , defaultPreset
    , findPreset
    )

{-| Verified AnTT source presets and live Cost Monoid generator.
Every preset below has been checked against the real `antt.wasm` binary.
-}

import Model exposing (BackupMode(..), CostDemo, Preset, PresetId(..))


allPresets : List Preset
allPresets =
    [ backupPreset Original
    , backupPreset Fixed
    , zlibBoundedPassPreset
    , zlibSpaceFailPreset
    , costPassPreset
    , costFailPreset
    , boolInvolPreset
    , boundsElimPreset
    ]


defaultPreset : Preset
defaultPreset =
    zlibBoundedPassPreset


findPreset : PresetId -> Preset
findPreset target =
    case target of
        BackupPreset mode ->
            backupPreset mode

        CostPassPreset ->
            costPassPreset

        CostFailPreset ->
            costFailPreset

        ZlibBoundedPassPreset ->
            zlibBoundedPassPreset

        ZlibSpaceFailPreset ->
            zlibSpaceFailPreset

        BoolInvolPreset ->
            boolInvolPreset

        BoundsElimPreset ->
            boundsElimPreset


backupPreset : BackupMode -> Preset
backupPreset mode =
    let
        ( slug, label, zeroRule ) =
            case mode of
                Original ->
                    ( "backup-original", "Backup · original", "save rest" )

                Fixed ->
                    ( "backup-fixed", "Backup · fixed", "put nul (put nul (save rest))" )
    in
    { id = BackupPreset mode
    , slug = slug
    , label = label
    , expectsPass = mode == Fixed
    , summary = "Does restoring a saved file give back the original bytes?"
    , source = """-- A tiny backup format. Zero is an escape byte.
-- A nonzero byte is represented by its value minus one.
-- The proof also covers values larger than 255.
pub data Nat : Type 0 where
  zero : Nat
  succ : Nat → Nat

pub data Byte : Type 0 where
  nul : Byte
  other : Nat → Byte

pub data File : Type 0 where
  empty : File
  put : Byte → File → File

pub save : File → File
save empty = empty
save (put nul rest) = """ ++ zeroRule ++ """
save (put (other n) rest) = put (other n) (save rest)

pub restore : File → File
restore empty = empty
restore (put nul empty) = empty
restore (put nul (put _ rest)) = put nul (restore rest)
restore (put (other n) rest) = put (other n) (restore rest)

pub data Same (x : File) : File → Type 0 where
  same : Same x x

-- A single test. Both versions pass on 01 02.
pub ordinary : File
ordinary = put (other zero) (put (other (succ zero)) empty)

pub example : Same (restore (save ordinary)) ordinary
unfolding ordinary save restore
example = same

-- Putting the same byte before two equal files keeps them equal.
pub keep : (b : Byte) → (x y : File) → Same x y → Same (put b x) (put b y)
keep b x _ same = same

-- Promise for every finite file. Consider an empty file,
-- then each possible first byte followed by the rest of the file.
pub round_trip : (xs : File) → Same (restore (save xs)) xs
unfolding save restore
round_trip empty = same
round_trip (put nul rest) = keep nul (restore (save rest)) rest (round_trip rest)
round_trip (put (other n) rest) = keep (other n) (restore (save rest)) rest (round_trip rest)

-- The three bytes 01 00 02 in the illustration.
pub tiny : File
tiny = put (other zero) (put nul (put (other (succ zero)) empty))

pub middle_byte : Same (restore (save tiny)) tiny
unfolding tiny save restore
middle_byte = same
"""
    }


zlibBoundedPassPreset : Preset
zlibBoundedPassPreset =
    { id = ZlibBoundedPassPreset
    , slug = "zlib-bounded-pass"
    , label = "Constant space, toy model (PASS)"
    , expectsPass = True
    , summary = "A toy model, and not zlib's code: two hand-written recurrences, one that always equals 2 and one that counts 1 per byte. AnTT proves those two facts for every n."
    , source = """-- A toy model of a loop's cost. It is written by hand, and it is not zlib's code.
-- The proof says that `loop_space n` equals 2 for every `n`, by induction.

pub data Nat : Type 0 where
  zero : Nat
  succ : Nat → Nat

pub data Bool : Type 0 where
  tt : Bool
  ff : Bool

pub data Id (A : Type 0) (x : A) : A → Type 0 where
  refl : Id A x x

pub max : Nat → Nat → Nat
max zero m = m
max (succ n) zero = succ n
max (succ n) (succ m) = succ (max n m)

pub leq : Nat → Nat → Bool
leq zero _ = tt
leq (succ _) zero = ff
leq (succ n) (succ m) = leq n m

pub n1 : Nat
n1 = succ zero

pub n2 : Nat
n2 = succ n1

pub n3 : Nat
n3 = succ n2

-- The model of a loop that uses the same stack space for every byte.
pub loop_space : Nat → Nat
loop_space zero = n2
loop_space (succ k) = max n2 (loop_space k)

pub loop_mem_bytes : Nat → Nat
loop_mem_bytes zero = zero
loop_mem_bytes (succ k) = succ (loop_mem_bytes k)

pub ap_max_n2 : (a b : Nat) → Id Nat a b → Id Nat (max n2 a) (max n2 b)
ap_max_n2 a _ refl = refl

-- Universal O(1) constant stack space theorem for EVERY input length `n : Nat`:
pub adler32_loop_const_space : (n : Nat) → Id Nat (loop_space n) n2
unfolding loop_space max n2 n1
adler32_loop_const_space zero = refl
adler32_loop_const_space (succ k) = ap_max_n2 (loop_space k) n2 (adler32_loop_const_space k)

-- Exact 1-byte-per-input-byte linear memory traffic theorem for ALL `n : Nat`:
pub ap_succ : (a b : Nat) → Id Nat a b → Id Nat (succ a) (succ b)
ap_succ a _ refl = refl

pub adler32_exact_traffic : (n : Nat) → Id Nat (loop_mem_bytes n) n
unfolding loop_mem_bytes
adler32_exact_traffic zero = refl
adler32_exact_traffic (succ k) = ap_succ (loop_mem_bytes k) k (adler32_exact_traffic k)

-- Declared O(1) stack budget `n2` holds:
pub adler32_fits_const_space : Id Bool (leq (loop_space n3) n2) tt
unfolding loop_space max leq n3 n2 n1
adler32_fits_const_space = refl
"""
    }


zlibSpaceFailPreset : Preset
zlibSpaceFailPreset =
    { id = ZlibSpaceFailPreset
    , slug = "zlib-space-fail"
    , label = "Growing space, toy model (FAIL)"
    , expectsPass = False
    , summary = "The same toy model with recursion in place of the loop. Its space grows with n, so the claim that it stays at 2 is false, and AnTT refuses it."
    , source = """-- A toy model of recursion, written by hand. It is not zlib's code.
-- Its space grows by 1 for each step (`rec_space (succ k) = add n1 (rec_space k)`).
-- The claim that it stays within 2 is false, so AnTT has to refuse it.

pub data Nat : Type 0 where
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

pub n1 : Nat
n1 = succ zero

pub n2 : Nat
n2 = succ n1

-- O(n) recursive Adler-32: each call pushes 1 frame on top of `n2`.
pub rec_space : Nat → Nat
rec_space zero = n2
rec_space (succ k) = add n1 (rec_space k)

-- Lying `cost space { n2 }` (O(1) constant budget) MUST FAIL even at `rem = 1`!
-- AnTT reduces `leq (rec_space n1) n2` (`3 <= 2`) to `ff`, refusing `refl : Id Bool ff tt`.
-- Try replacing `add n1` above with `max n2` (after defining `max`) or switch to the PASS preset!
pub adler_rec_violates_const_space : Id Bool (leq (rec_space n1) n2) tt
unfolding rec_space add leq n2 n1
adler_rec_violates_const_space = refl
"""
    }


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
    , label = "Bounds check, fixed numbers"
    , expectsPass = True
    , summary = "A toy example on fixed numbers: in a 10-byte buffer, indexes 2 to 5, 8 and 9 pass the bounds check, and index 10 traps."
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
