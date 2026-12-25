# One Source, Four Goals (`lab/validator/conjunction/`)

Works toward **four simultaneous guarantees** on **ONE single Rattle source file** ([src/main.rt](src/main.rt)):

1. **Proved source contracts, with the binaries executed in an instruction model**:
   - Frontend `rattle theorem` proves `#![total]` termination, the return value of `run` (from the old bytes 0, 1 and 63 and `key`), and `ensures exact_exit { result ≡ 73 }` on `main`.
   - `lab/validator/` (113 controls covering MIR, binaries, cost claims, key lists, hardware records and the models) parses the MIR header and application crate, and decodes and executes all 3 compiled binaries (`x86-64` AVX2 ELF64, `ARM64` NEON ELF64, Darwin Mach-O Apple M4 Max `FEAT_SME2`) inside AnTT on fixed inputs. The checker matches the ordered direct-call observations from `main`, including scalar arguments, results and pointed-to bytes at entry and return, and the exit code. Nothing is proved for other inputs, so `x86_64-emit`, `arm64-emit`, `llvm-mc` and `ld.lld` are still trusted ([audit](../../../docs/plan_context/audit/round2.md)).
2. **The same results under all 6 hardware profiles, on fixed inputs**:
   - `six_profile_cross_arch_binary_equivalence` bundles six modeled runs of the whole program. All return 73. Five check exactly 194 bytes of buffer traffic, and Linux NEON checks at most 196. The profiles are x86-64 AVX2, x86-64 Scalar, ARM64 Linux NEON, Darwin Apple M4 Max `FEAT_SME2` (`svl = 64`), Darwin Short-SVL (`svl = 32`), and Darwin NEON. Separate direct tests of `run` use eight keys. The Darwin runs start from a warm capability word.
3. **Compile-time checks on MIR costs, plus machine measurements for the runs above. Not yet proved** ([what is missing](../../../docs/plan_context/cost/proving_the_count.md)):
   - Frontend `#![bounded]` checks limits on `cost steps`, `cost mem_bytes` (`131` on `run`, `260` on `main`), and `O(1)` `cost space` (`256` / `512`), enforced by tight `N-1` (`259` fails!) negative control.
   - The emitters, which are trusted, leave out all 6 runtime bounds checks and all per-call stack guards. The runs above stay within retired-instruction (`<= 381` AVX2 / `<= 806` x64 scalar / `<= 285` NEON / `<= 182` SME2 / `<= 302` short-SVL) and stack-depth limits.
4. **A replay, with runs on physical hardware as separate tests**. The 64-byte replay compares two ELF executables and a Mach-O object with the checked bytes. It runs the x86-64 ELF locally, and with `--m4max` it links a fresh Darwin executable on the Mac and tests its exit.
   ```bash
   # Complete 5-step replay on x86-64 Linux:
   bash lab/validator/conjunction/replay.sh

   # Also link and run a fresh Darwin executable on a Mac:
   bash lab/validator/conjunction/replay.sh --m4max
   ```
