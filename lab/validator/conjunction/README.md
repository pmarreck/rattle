# Single-Source Simultaneous Four-Guarantee Conjunction (`lab/validator/conjunction/`)

Demonstrates **all four simultaneous guarantees** on **ONE single Rattle source file** ([src/main.rt](src/main.rt)):

1. **Mechanically verified functional correctness down to executable machine bytes**:
   - Frontend `rattle theorem` proves `#![total]` termination, per-byte functional postcondition on `run` (untouched `buf[0]`, every byte `1..64` XORed with `key`), and `ensures exact_exit { result ≡ 73 }` on `main`.
   - `lab/validator/` (217/217 AnTT decls, 32/32 binary-level negative controls) parses the exact serialized `MirFile` (`sha256: 1d5e718bf49ef222d9803109a0dff2dc0e24d8db320e695ba5dac30d926f5c2e`) and decodes/executes all 3 compiled binaries (`x86-64` AVX2 ELF64, `ARM64` NEON ELF64, Darwin Mach-O Apple M4 Max `FEAT_SME2`) directly inside AnTT with zero trust in `x86_64-emit`, `arm64-emit`, `llvm-mc`, or `ld.lld`.
2. **Bit-identical deterministic results across all 6 hardware profiles**:
   - `six_profile_cross_arch_binary_equivalence` proves bit-identical execution (`exit = 73`, exact `194`B buffer traffic, all 8 guarded nonuniform 66-byte runtime keys) across x86-64 AVX2, x86-64 Scalar, ARM64 Linux NEON, Darwin Apple M4 Max `FEAT_SME2` (`svl = 64`), Darwin Short-SVL (`svl = 32`), and Darwin NEON.
3. **Compile-time-proved CPU and memory resource ceilings permitting safe check elimination**:
   - Frontend `#![bounded]` proves `cost steps`, exact `cost mem_bytes` (`131` on `run`, `260` on `main`), and `O(1)` `cost space` (`256` / `512`), enforced by tight `N-1` (`259` fails!) negative control.
   - Backend eliminates all 6 runtime bounds checks and all per-call stack guards, with retired-instruction (`<= 381` AVX2 / `<= 806` x64 scalar / `<= 285` NEON / `<= 182` SME2 / `<= 302` short-SVL) and stack-depth ceilings independently certified on the decoded machine bytes.
4. **Fully reproducible offline Nix replay & physical hardware execution**:
   ```bash
   # Complete 5-step replay on x86-64 Linux:
   bash lab/validator/conjunction/replay.sh

   # Include live linked Darwin Mach-O execution on physical Apple M4 Max:
   bash lab/validator/conjunction/replay.sh --m4max
   ```
