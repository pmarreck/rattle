# A 77-Byte Program Through Every Stage (`lab/validator/conjunction_77/`)

This crate works toward the Codex adversarial vertical milestone on **one single Rattle source file** ([`src/main.rt`](src/main.rt)):

- **Non-vector-multiple 77-byte nonuniform buffer**: `buf[0] = 7`, `buf[1..76] = 0x10`, `buf[76] = 9`. Because `77` is not divisible by `16`, `32`, or `64`, **every** SIMD engine (AVX2 32B, NEON 16B, and Apple M4 Max SME2 64B) must execute both vector loops **and** scalar/predicated tails.
- **Two compositional nonzero-start runtime-key kernels**:
  1. `i = 1..77`: `buf[i] = buf[i] ^ k1` (`vpxor` / `eor v0.16b` / `eor z0.b`)
  2. `j = 2..77`: `buf[j] = buf[j].wrapping_add(k2)` (`vpaddb` / `add v0.16b` / `add z0.b`)
- **Known to be wrong (2026-12-24)**: both `cost space` limits in `src/main.rt` are too low. `run` promises 256 and the compiler, with revised prices, counts 288. `main` promises 512 and it counts 541. The published compiler still accepts them. A fix is being tested.
- **Toward four simultaneous guarantees**:
  1. **Frontend `#![total]` + functional `ensures`, proved, and `#![bounded]` limits, checked**: by `rattle contracts` + `rattle theorem` (`cost steps { 3590 }` on `run`, `{ 4500 }` on `main`, two loop invariants in [`proofs/Invariants.antt`](proofs/Invariants.antt) and [`proofs/Lib.antt`](proofs/Lib.antt), `ensures exact_exit { result ≡ 171 }`), with tight `N-1` (`steps = 3589`) and false-exit (`172`) MFIC refusals.
  2. **Linked executables decoded and executed in an instruction model on fixed inputs (including linked Darwin `MH_EXECUTE`)**: [`../src/WitnessConj77.antt`](../src/WitnessConj77.antt) parses the MIR header and application crate, and decodes a linked x86-64 AVX2 ELF64 (2,280 B), a linked ARM64 NEON ELF64 (1,856 B), and a linked 50,096 B Darwin Apple M4 Max `MH_EXECUTE` (enforcing W^X across all 5 `LC_SEGMENT_64` segments, `LC_MAIN` `entryoff == text_off`, and that each `bl` goes to the text or the stub range). The stub code, segment mapping, `adrp` targets and initial data are not checked, so `ld64` stays in the TCB. The binaries are compared with a run of the MIR on the same fixed inputs.
  3. **Six modeled profiles (`conj77_six_profile_full_buffer_equivalence`)**: the whole runs check at most 391 bytes of buffer traffic. Separate direct calls check 77 bytes and two guards for each of five key pairs under six profiles. The Darwin runs start from a warm capability word. Instruction limits of the whole runs: (`x86-64` AVX2 `<=689` insts, `x86-64` Scalar `<=1455` insts, `ARM64` Linux NEON `<=535` insts, Apple M4 Max `FEAT_SME2` `svl=64` `<=281` insts, Short-SVL `svl=32` `<=559` insts, Darwin NEON `<=559` insts). The emitters, which are trusted, report that they left out 10 of 10 bounds checks.
  4. **A replay, with runs on physical hardware as separate tests**. The 77-byte replay compares the MIR header, the MIR of the application crate and two ELF executables with the checked bytes. It runs the x86-64 ELF locally, and with `--m4max` it links a fresh Darwin executable on the Mac and tests its exit.
     ```bash
     bash lab/validator/conjunction_77/replay.sh --m4max
     ```
