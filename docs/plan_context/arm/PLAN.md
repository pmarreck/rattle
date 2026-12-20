# PLAN

Standalone AnTT on macOS and Linux ARM64. See [trial notes](results.md) and [prior estimates](../estimates.md). ETC values are initial agent work hours.

## Native checker
- [x] Pin the native Rust tools and audit CPU features, allocation, page size and ABI assumptions. (ETC: 1.5, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a2937ddf987d6491c154708f327c20, done: 2026-12-20T07:50:42.336617565-05:00)
- [x] Qualify Apple Silicon with the proof suite and both refusal controls in two independent runs. (ETC: 1, impact: 10, exposure: 5, upfront: 4, carrying: 2, id: 01a2937ddfdb706a988ec9c579e27187, done: 2026-12-20T08:12:45.230667630-05:00)
- [x] Qualify Linux AArch64 with the same controls on a native host or hardware-accelerated guest. (ETC: 2.5, impact: 10, exposure: 5, upfront: 5, carrying: 2, id: 01a2937de017731ea91a3192d700b70c, done: 2026-12-20T07:56:30.909982962-05:00)
- [x] Check the x86 regression suite, record elapsed times and revise the next estimate. (ETC: 1, impact: 10, exposure: 5, upfront: 3, carrying: 2, id: 01a2937de0957af0a5893dac785c25b3, done: 2026-12-20T08:22:27.138375318-05:00)

## Native SIMD

- [x] Check 16-lane byte XOR against a scalar oracle on both hosts, inspect generated EOR and detect changed inputs. (ETC: 0.5, impact: 10, exposure: 5, upfront: 3, carrying: 2, id: 01a2938401fb74f48fd9ee49afc6e4b1, done: 2026-12-20T07:56:30.997675874-05:00)
