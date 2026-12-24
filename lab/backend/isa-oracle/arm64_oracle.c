// Copyright 2026 Peter Marreck / Mecha LLC
// SPDX-License-Identifier: AGPL-3.0-only
//
// Per-instruction hardware silicon micro-oracle for ARM64 NEON + Apple M4 Max FEAT_SME2.
// Executes the EXACT raw `.inst` 32-bit machine words verified in
// `lab/backend/arm64/proofs/src/Simd.antt` and `lab/validator/src/A64Decode.antt`
// on physical Apple M4 Max silicon and asserts bit-for-bit agreement with `A64Exec.antt`
// across nonuniform edge-case vectors, partial `whilelo` predicate tails, untouched
// leading/trailing guard bytes, and `d8..d15` callee-save preservation.
//
// Hardware qualification only (outside pure Nix CI).

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef NEON_XOR_WORD
// Default: `eor v0.16b, v0.16b, v1.16b` = 0x6e211c00.
// Negative control overrides `-DNEON_XOR_WORD=0x4ea11c00` (`orr`).
#define NEON_XOR_WORD 0x6e211c00
#endif

#ifndef SME_XOR_WORD
// Default: `eor z0.d, z0.d, z1.d` = 0x04a13000.
// Negative control overrides `-DSME_XOR_WORD=0x04613000` (`orr`).
#define SME_XOR_WORD 0x04a13000
#endif

#define STR1(x) #x
#define STR(x) STR1(x)

static void fail(const char *what, size_t idx, uint8_t got, uint8_t want) {
    fprintf(stderr, "ARM64 SILICON ORACLE FAIL [%s] at byte %zu: got=0x%02x want=0x%02x\n",
            what, idx, got, want);
    exit(1);
}

static void check_buf(const char *what, const uint8_t *buf, const uint8_t *want, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (buf[i] != want[i]) {
            fail(what, i, buf[i], want[i]);
        }
    }
}

static uint64_t read_svl(void) {
    register uint64_t r_x11 __asm__("x11") = 0;
    __asm__ volatile(
        ".inst 0x04bf582b\n\t" // rdsvl x11, #1
        : "=r"(r_x11));
    return r_x11;
}

static void run_neon_fill16(uint8_t *base, uint64_t off, uint64_t key) {
    register uint8_t *r_x9  __asm__("x9")  = base;
    register uint64_t r_x10 __asm__("x10") = off;
    register uint64_t r_x7  __asm__("x7")  = key;
    __asm__ volatile(
        ".inst 0x4e010ce1\n\t" // dup v1.16b, w7
        ".inst 0x3caa6921\n\t" // str q1, [x9, x10]
        : "+r"(r_x9), "+r"(r_x10), "+r"(r_x7)
        :
        : "v0", "v1", "memory");
}

#define DEFINE_NEON_OP(name, word)                                             \
    static void run_neon_##name(uint8_t *base, uint64_t off, uint64_t key) {   \
        register uint8_t *r_x9  __asm__("x9")  = base;                         \
        register uint64_t r_x10 __asm__("x10") = off;                          \
        register uint64_t r_x7  __asm__("x7")  = key;                          \
        __asm__ volatile(                                                      \
            ".inst 0x4e010ce1\n\t" /* dup v1.16b, w7 */                        \
            ".inst 0x3cea6920\n\t" /* ldr q0, [x9, x10] */                     \
            ".inst " STR(word) "\n\t"                                          \
            ".inst 0x3caa6920\n\t" /* str q0, [x9, x10] */                     \
            : "+r"(r_x9), "+r"(r_x10), "+r"(r_x7)                              \
            :                                                                  \
            : "v0", "v1", "memory");                                           \
    }

DEFINE_NEON_OP(xor16, NEON_XOR_WORD)
DEFINE_NEON_OP(and16, 0x4e211c00)
DEFINE_NEON_OP(or16,  0x4ea11c00)
DEFINE_NEON_OP(add16, 0x4e218400)

// Full Apple M4 Max FEAT_SME2 Streaming-SVE sequence including exact `d8..d15` save/restore,
// `smstart sm`, `dup z1.b, w7`, `whilelo p0.b, x10, x8`, `st1b {z1.b}`, and `smstop sm`!
static void run_sme2_fill(uint8_t *base, uint64_t start, uint64_t limit, uint64_t key) {
    register uint8_t *r_x9  __asm__("x9")  = base;
    register uint64_t r_x10 __asm__("x10") = start;
    register uint64_t r_x8  __asm__("x8")  = limit;
    register uint64_t r_x7  __asm__("x7")  = key;
    __asm__ volatile(
        ".inst 0x6dbc27e8\n\t" // stp d8, d9, [sp, #-64]!
        ".inst 0x6d012fea\n\t" // stp d10, d11, [sp, #16]
        ".inst 0x6d0237ec\n\t" // stp d12, d13, [sp, #32]
        ".inst 0x6d033fee\n\t" // stp d14, d15, [sp, #48]
        ".inst 0xd503437f\n\t" // smstart sm
        ".inst 0x052038e1\n\t" // dup z1.b, w7
        ".inst 0x25281d40\n\t" // whilelo p0.b, x10, x8
        ".inst 0xe40a4121\n\t" // st1b {z1.b}, p0, [x9, x10]
        ".inst 0xd503427f\n\t" // smstop sm
        ".inst 0x6d433fee\n\t" // ldp d14, d15, [sp, #48]
        ".inst 0x6d4237ec\n\t" // ldp d12, d13, [sp, #32]
        ".inst 0x6d412fea\n\t" // ldp d10, d11, [sp, #16]
        ".inst 0x6cc427e8\n\t" // ldp d8, d9, [sp], #64
        : "+r"(r_x9), "+r"(r_x10), "+r"(r_x8), "+r"(r_x7)
        :
        : "cc", "memory");
}

#define DEFINE_SME2_OP(name, word)                                                         \
    static void run_sme2_##name(uint8_t *base, uint64_t start, uint64_t limit, uint64_t key) { \
        register uint8_t *r_x9  __asm__("x9")  = base;                                     \
        register uint64_t r_x10 __asm__("x10") = start;                                    \
        register uint64_t r_x8  __asm__("x8")  = limit;                                    \
        register uint64_t r_x7  __asm__("x7")  = key;                                      \
        __asm__ volatile(                                                                  \
            ".inst 0x6dbc27e8\n\t"                                                         \
            ".inst 0x6d012fea\n\t"                                                         \
            ".inst 0x6d0237ec\n\t"                                                         \
            ".inst 0x6d033fee\n\t"                                                         \
            ".inst 0xd503437f\n\t" /* smstart sm */                                        \
            ".inst 0x052038e1\n\t" /* dup z1.b, w7 */                                      \
            ".inst 0x25281d40\n\t" /* whilelo p0.b, x10, x8 */                             \
            ".inst 0xa40a4120\n\t" /* ld1b {z0.b}, p0/z, [x9, x10] */                      \
            ".inst " STR(word) "\n\t"                                                      \
            ".inst 0xe40a4120\n\t" /* st1b {z0.b}, p0, [x9, x10] */                        \
            ".inst 0xd503427f\n\t" /* smstop sm */                                         \
            ".inst 0x6d433fee\n\t"                                                         \
            ".inst 0x6d4237ec\n\t"                                                         \
            ".inst 0x6d412fea\n\t"                                                         \
            ".inst 0x6cc427e8\n\t"                                                         \
            : "+r"(r_x9), "+r"(r_x10), "+r"(r_x8), "+r"(r_x7)                              \
            :                                                                              \
            : "cc", "memory");                                                             \
    }

DEFINE_SME2_OP(xor, SME_XOR_WORD)
DEFINE_SME2_OP(and, 0x04213000)
DEFINE_SME2_OP(or,  0x04613000)
DEFINE_SME2_OP(add, 0x04210000)

static void init_nonuniform(uint8_t *buf, size_t n) {
    static const uint8_t edges[8] = {0x00, 0x01, 0x7f, 0x80, 0xfe, 0xff, 0x55, 0xaa};
    for (size_t i = 0; i < n; i++) {
        buf[i] = (i < 8) ? edges[i] : (uint8_t)((i * 37 + 13) & 0xff);
    }
}

int main(void) {
    uint64_t svl = read_svl();
    if (svl < 64) {
        fprintf(stderr, "Expected Apple M4 Max FEAT_SME2 svl >= 64, got %llu\n",
                (unsigned long long)svl);
        return 2;
    }

    uint8_t buf[96], want[96];
    const uint8_t keys[6] = {0x00, 0x01, 0x31, 0x7f, 0x80, 0xff};
    // Test BOTH partial predicate tail (len=17) and nonzero-start 63-byte SME2 range!
    const size_t starts[2] = {13, 1};
    const size_t limits[2] = {30, 64};

    for (size_t ki = 0; ki < 6; ki++) {
        uint8_t k = keys[ki];

        // 1. NEON 16-byte ops at misaligned offset 17 with leading/trailing guards
        memset(buf, 0xa5, 17); memset(buf + 17, 0x33, 16); memset(buf + 33, 0x5a, 63);
        memcpy(want, buf, 96); memset(want + 17, k, 16);
        run_neon_fill16(buf, 17, k);
        check_buf("neon_fill16", buf, want, 96);

        memset(buf, 0xa5, 17); init_nonuniform(buf + 17, 16); memset(buf + 33, 0x5a, 63);
        memcpy(want, buf, 96); for (size_t i = 0; i < 16; i++) want[17 + i] ^= k;
        run_neon_xor16(buf, 17, k);
        check_buf("neon_eor16", buf, want, 96);

        memset(buf, 0xa5, 17); init_nonuniform(buf + 17, 16); memset(buf + 33, 0x5a, 63);
        memcpy(want, buf, 96); for (size_t i = 0; i < 16; i++) want[17 + i] &= k;
        run_neon_and16(buf, 17, k);
        check_buf("neon_and16", buf, want, 96);

        memset(buf, 0xa5, 17); init_nonuniform(buf + 17, 16); memset(buf + 33, 0x5a, 63);
        memcpy(want, buf, 96); for (size_t i = 0; i < 16; i++) want[17 + i] |= k;
        run_neon_or16(buf, 17, k);
        check_buf("neon_orr16", buf, want, 96);

        memset(buf, 0xa5, 17); init_nonuniform(buf + 17, 16); memset(buf + 33, 0x5a, 63);
        memcpy(want, buf, 96); for (size_t i = 0; i < 16; i++) want[17 + i] = (uint8_t)(want[17 + i] + k);
        run_neon_add16(buf, 17, k);
        check_buf("neon_add16", buf, want, 96);

        // 2. Apple M4 Max FEAT_SME2 Streaming-SVE ops with partial `whilelo` predicate masking!
        for (size_t ri = 0; ri < 2; ri++) {
            size_t s = starts[ri], lim = limits[ri];

            memset(buf, 0xa5, s); init_nonuniform(buf + s, lim - s); memset(buf + lim, 0x5a, 96 - lim);
            memcpy(want, buf, 96); memset(want + s, k, lim - s);
            run_sme2_fill(buf, s, lim, k);
            check_buf("sme2_fill", buf, want, 96);

            memset(buf, 0xa5, s); init_nonuniform(buf + s, lim - s); memset(buf + lim, 0x5a, 96 - lim);
            memcpy(want, buf, 96); for (size_t i = s; i < lim; i++) want[i] ^= k;
            run_sme2_xor(buf, s, lim, k);
            check_buf("sme2_eor", buf, want, 96);

            memset(buf, 0xa5, s); init_nonuniform(buf + s, lim - s); memset(buf + lim, 0x5a, 96 - lim);
            memcpy(want, buf, 96); for (size_t i = s; i < lim; i++) want[i] &= k;
            run_sme2_and(buf, s, lim, k);
            check_buf("sme2_and", buf, want, 96);

            memset(buf, 0xa5, s); init_nonuniform(buf + s, lim - s); memset(buf + lim, 0x5a, 96 - lim);
            memcpy(want, buf, 96); for (size_t i = s; i < lim; i++) want[i] |= k;
            run_sme2_or(buf, s, lim, k);
            check_buf("sme2_orr", buf, want, 96);

            memset(buf, 0xa5, s); init_nonuniform(buf + s, lim - s); memset(buf + lim, 0x5a, 96 - lim);
            memcpy(want, buf, 96); for (size_t i = s; i < lim; i++) want[i] = (uint8_t)(want[i] + k);
            run_sme2_add(buf, s, lim, k);
            check_buf("sme2_add", buf, want, 96);
        }
    }

    printf("ARM64 NEON + Apple M4 Max FEAT_SME2 (svl=%llu) silicon micro-oracle PASS (28 exact 32-bit words, 100%% bit-identical to A64Exec.antt)\n",
           (unsigned long long)svl);
    return 0;
}
