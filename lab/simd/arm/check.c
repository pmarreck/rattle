// Fixed-size differential test. Use one generated pair of vectors for each
// pair of bytes. At any fixed lane, the offsets permute each input domain.
#include <stdint.h>
#include <stdio.h>
#if defined(__APPLE__)
#include <sys/sysctl.h>
#elif defined(__linux__)
#include <sys/auxv.h>
#else
#error Unsupported ARM test host
#endif

typedef void xor16(const uint8_t a[16], const uint8_t b[16], uint8_t out[16]);
extern xor16 xor_neon;

static int has_neon(void) {
#if defined(__APPLE__)
    int enabled = 0;
    size_t size = sizeof enabled;
    return sysctlbyname("hw.optional.neon", &enabled, &size, NULL, 0) == 0
        && size == sizeof enabled && enabled == 1;
#else
    return (getauxval(AT_HWCAP) & HWCAP_ASIMD) != 0;
#endif
}

static void xor_scalar(const uint8_t a[16], const uint8_t b[16], uint8_t out[16]) {
    for (int i = 0; i < 16; i++) out[i] = a[i] ^ b[i];
}

static xor16 *select_xor(int available) {
    return available ? xor_neon : xor_scalar;
}

static unsigned mismatches(xor16 *compute, unsigned a, unsigned b, int corrupt) {
    uint8_t left[16], right[16], expected[16], got[16];
    for (int i = 0; i < 16; i++) {
        left[i] = (uint8_t)(a + 17 * i);
        right[i] = (uint8_t)(b + 29 * i);
        expected[i] = (left[i] | right[i]) & ~(left[i] & right[i]);
        got[i] = (uint8_t)~expected[i];
    }
    if (corrupt) right[7] ^= 1;
    compute(left, right, got);
    unsigned mask = 0;
    for (int i = 0; i < 16; i++) {
        if (expected[i] != got[i]) mask |= 1u << i;
    }
    return mask;
}

int main(void) {
    xor16 *fallback = select_xor(0);
    xor16 *native = select_xor(has_neon());
    if (fallback != xor_scalar || native != xor_neon) {
        fputs("ARM qualification requires both NEON and scalar paths\n", stderr);
        return 1;
    }
    for (unsigned a = 0; a < 256; a++) {
        for (unsigned b = 0; b < 256; b++) {
            if (mismatches(fallback, a, b, 0) || mismatches(native, a, b, 0)) {
                fprintf(stderr, "XOR mismatch for a=%u b=%u\n", a, b);
                return 1;
            }
        }
    }
    if (mismatches(native, 0, 0, 1) != (1u << 7)) {
        fputs("mutation must disagree in exactly lane 7\n", stderr);
        return 1;
    }
    puts("NEON and scalar XOR agreed with the oracle on 65536 vectors, mutation detected in lane 7");
    return 0;
}
