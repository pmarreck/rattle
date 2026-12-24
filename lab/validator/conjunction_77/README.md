# Complete Codex Vertical Conjunction (`lab/validator/conjunction_77/`)

This crate achieves the complete Codex adversarial vertical milestone on **one single Rattle source file** ([`src/main.rt`](src/main.rt)):

- **Non-vector-multiple 77-byte nonuniform buffer**: `buf[0] = 7`, `buf[1..76] = 0x10`, `buf[76] = 9`. Because `77` is not divisible by `16`, `32`, or `64`, **every** SIMD engine (AVX2 32B, NEON 16B, and Apple M4 Max SME2 64B) must execute both vector loops **and** scalar/predicated tails.
- **Two compositional nonzero-start runtime-key kernels**:
  1. `i = 1..77`: `buf[i] = buf[i] ^ k1` (`vpxor` / `eor v0.16b` / `eor z0.b`)
  2. `j = 2..77`: `buf[j] = buf[j].wrapping_add(k2)` (`vpaddb` / `add v0.16b` / `add z0.b`)
- **All four simultaneous guarantees**:
  1. **Frontend `#![total]` + `#![bounded]` + functional `ensures`**: proved by `rattle contracts` + `rattle theorem` (`cost steps { 3590 }` on `run`, two loop invariants in [`proofs/Invariants.antt`](proofs/Invariants.antt) and [`proofs/Lib.antt`](proofs/Lib.antt), `ensures exact_exit { result ≡ 171 }`), with tight `N-1` (`steps = 3589`) and false-exit (`172`) MFIC refusals.
  2. **Binary translation validation down to real linked executables (including linked Darwin `MH_EXECUTE`)**: [`../src/WitnessConj77.antt`](../src/WitnessConj77.antt) decodes the exact serialized `MirFile` (`sha256: 3bf0cc19...`), real linked x86-64 AVX2 ELF64 (2,280 B), real linked ARM64 NEON ELF64 (1,856 B), and real linked 50,096 B Darwin Apple M4 Max `MH_EXECUTE` (enforcing W^X across all 5 `LC_SEGMENT_64` segments, `LC_MAIN` `entryoff == text_off`, and closed-world `__TEXT,__stubs` `bl` targets — removing even Apple's `ld64` linker from the TCB!).
  3. **Full 77-byte + 2 guard-byte 6-profile equivalence (`conj77_six_profile_full_buffer_equivalence`)**: verifies all 79 bytes across 5 nonuniform runtime `(k1, k2)` key pairs across all 6 linked hardware profiles (`x86-64` AVX2 `<=689` insts, `x86-64` Scalar `<=1455` insts, `ARM64` Linux NEON `<=535` insts, Apple M4 Max `FEAT_SME2` `svl=64` `<=281` insts, Short-SVL `svl=32` `<=559` insts, Darwin NEON `<=559` insts), with `10/10` bounds checks eliminated and exact `391` B linear buffer traffic.
  4. **Offline Nix replay + physical silicon execution**:
     ```bash
     bash lab/validator/conjunction_77/replay.sh --m4max
     ```
