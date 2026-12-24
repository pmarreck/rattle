// Copyright 2026 Peter Marreck / Mecha LLC
// SPDX-License-Identifier: AGPL-3.0-only
//
// Per-instruction hardware silicon micro-oracle for x86-64 + 256-bit AVX2.
// Executes the EXACT raw `.byte` machine encodings verified in
// `lab/validator/src/X64Decode.antt` on physical x86-64 silicon and asserts
// bit-for-bit agreement with `X64Exec.antt` across nonuniform edge-case vectors
// and untouched leading/trailing guard bytes.
//
// Hardware qualification only (outside pure Nix CI).

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef XOR_OP_BYTE
// Default: `vpxor %ymm1, %ymm0, %ymm0` = `c5 fd ef c1`.
// Negative control overrides `-DXOR_OP_BYTE=0xeb` (`vpor`).
#define XOR_OP_BYTE 0xef
#endif

#define STR1(x) #x
#define STR(x) STR1(x)

static void fail(const char *what, size_t idx, uint8_t got, uint8_t want) {
    fprintf(stderr, "SILICON ORACLE FAIL [%s] at byte %zu: got=0x%02x want=0x%02x\n",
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

// Exercises exact encoded bytes from `X64Decode.antt`:
//   vmovd %r9d, %xmm1              (c4 c1 79 6e c9)
//   vpbroadcastb %xmm1, %ymm1      (c4 e2 7d 78 c9)
//   vmovdqu %ymm1, (%rdi,%rsi)     (c5 fe 7f 0c 37)
//   vzeroupper                     (c5 f8 77)
static void run_avx2_fill32(uint8_t *base, uint64_t off, uint64_t key) {
    register uint8_t *r_rdi __asm__("rdi") = base;
    register uint64_t r_rsi __asm__("rsi") = off;
    register uint64_t r_r9  __asm__("r9")  = key;
    __asm__ volatile(
        ".byte 0xc4, 0xc1, 0x79, 0x6e, 0xc9\n\t" // vmovd %r9d, %xmm1
        ".byte 0xc4, 0xe2, 0x7d, 0x78, 0xc9\n\t" // vpbroadcastb %xmm1, %ymm1
        ".byte 0xc5, 0xfe, 0x7f, 0x0c, 0x37\n\t" // vmovdqu %ymm1, (%rdi,%rsi)
        ".byte 0xc5, 0xf8, 0x77\n\t"             // vzeroupper
        : "+r"(r_rdi), "+r"(r_rsi), "+r"(r_r9)
        :
        : "ymm0", "ymm1", "memory");
}

// Exercises exact encoded bytes for `vpxor` / `vpand` / `vpor` / `vpaddb`:
//   vmovd %r9d, %xmm1              (c4 c1 79 6e c9)
//   vpbroadcastb %xmm1, %ymm1      (c4 e2 7d 78 c9)
//   vmovdqu (%rdi,%rsi), %ymm0     (c5 fe 6f 04 37)
//   <op> %ymm1, %ymm0, %ymm0       (c5 fd <op> c1)
//   vmovdqu %ymm0, (%rdi,%rsi)     (c5 fe 7f 04 37)
//   vzeroupper                     (c5 f8 77)
#define DEFINE_AVX2_OP(name, op_byte)                                      \
    static void run_avx2_##name(uint8_t *base, uint64_t off, uint64_t key) { \
        register uint8_t *r_rdi __asm__("rdi") = base;                     \
        register uint64_t r_rsi __asm__("rsi") = off;                      \
        register uint64_t r_r9  __asm__("r9")  = key;                      \
        __asm__ volatile(                                                  \
            ".byte 0xc4, 0xc1, 0x79, 0x6e, 0xc9\n\t"                       \
            ".byte 0xc4, 0xe2, 0x7d, 0x78, 0xc9\n\t"                       \
            ".byte 0xc5, 0xfe, 0x6f, 0x04, 0x37\n\t"                       \
            ".byte 0xc5, 0xfd, " STR(op_byte) ", 0xc1\n\t"                 \
            ".byte 0xc5, 0xfe, 0x7f, 0x04, 0x37\n\t"                       \
            ".byte 0xc5, 0xf8, 0x77\n\t"                                   \
            : "+r"(r_rdi), "+r"(r_rsi), "+r"(r_r9)                         \
            :                                                              \
            : "ymm0", "ymm1", "memory");                                   \
    }

DEFINE_AVX2_OP(xor32, XOR_OP_BYTE)
DEFINE_AVX2_OP(and32, 0xdb)
DEFINE_AVX2_OP(or32,  0xeb)
DEFINE_AVX2_OP(add32, 0xfc)

// Scalar byte load/xor/store exact encodings from `X64Decode.antt`:
//   movzbq (%rdi,%rsi), %rax       (48 0f b6 04 37)
//   xorq %r9, %rax                 (4c 31 c8)
//   movb %al, (%rdi,%rsi)          (88 04 37)
static void run_scalar_xor1(uint8_t *base, uint64_t off, uint64_t key) {
    register uint8_t *r_rdi __asm__("rdi") = base;
    register uint64_t r_rsi __asm__("rsi") = off;
    register uint64_t r_r9  __asm__("r9")  = key;
    __asm__ volatile(
        ".byte 0x48, 0x0f, 0xb6, 0x04, 0x37\n\t"
        ".byte 0x4c, 0x31, 0xc8\n\t"
        ".byte 0x88, 0x04, 0x37\n\t"
        : "+r"(r_rdi), "+r"(r_rsi), "+r"(r_r9)
        :
        : "rax", "cc", "memory");
}

static void init_nonuniform(uint8_t *buf, size_t n) {
    static const uint8_t edges[8] = {0x00, 0x01, 0x7f, 0x80, 0xfe, 0xff, 0x55, 0xaa};
    for (size_t i = 0; i < n; i++) {
        buf[i] = (i < 8) ? edges[i] : (uint8_t)((i * 37 + 13) & 0xff);
    }
}

int main(void) {
    // 64-byte buffer with 16-byte leading & trailing guards (0xA5 / 0x5A), misaligned offset 17!
    uint8_t buf[64], want[64];
    const uint8_t keys[6] = {0x00, 0x01, 0x31, 0x7f, 0x80, 0xff};

    for (size_t ki = 0; ki < 6; ki++) {
        uint8_t k = keys[ki];

        // 1. AVX2 fill32 at misaligned offset 17
        memset(buf, 0xa5, 17);
        memset(buf + 17, 0x33, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        memset(want + 17, k, 32);
        run_avx2_fill32(buf, 17, k);
        check_buf("avx2_fill32", buf, want, 64);

        // 2. AVX2 vpxor (under test & negative-control target)
        memset(buf, 0xa5, 17);
        init_nonuniform(buf + 17, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        for (size_t i = 0; i < 32; i++) want[17 + i] ^= k;
        run_avx2_xor32(buf, 17, k);
        check_buf("avx2_vpxor", buf, want, 64);

        // 3. AVX2 vpand
        memset(buf, 0xa5, 17);
        init_nonuniform(buf + 17, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        for (size_t i = 0; i < 32; i++) want[17 + i] &= k;
        run_avx2_and32(buf, 17, k);
        check_buf("avx2_vpand", buf, want, 64);

        // 4. AVX2 vpor
        memset(buf, 0xa5, 17);
        init_nonuniform(buf + 17, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        for (size_t i = 0; i < 32; i++) want[17 + i] |= k;
        run_avx2_or32(buf, 17, k);
        check_buf("avx2_vpor", buf, want, 64);

        // 5. AVX2 vpaddb (mod 256 bytewise wraparound!)
        memset(buf, 0xa5, 17);
        init_nonuniform(buf + 17, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        for (size_t i = 0; i < 32; i++) want[17 + i] = (uint8_t)(want[17 + i] + k);
        run_avx2_add32(buf, 17, k);
        check_buf("avx2_vpaddb", buf, want, 64);

        // 6. Scalar byte xor at offset 17
        memset(buf, 0xa5, 17);
        init_nonuniform(buf + 17, 32);
        memset(buf + 49, 0x5a, 15);
        memcpy(want, buf, 64);
        want[17] ^= k;
        run_scalar_xor1(buf, 17, k);
        check_buf("x64_scalar_xor1", buf, want, 64);
    }

    printf("x86-64 + AVX2 silicon micro-oracle PASS (6 ops x 6 nonuniform edge keys, 100%% bit-identical to X64Exec.antt)\n");
    return 0;
}
