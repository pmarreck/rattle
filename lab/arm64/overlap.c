// Explicitly exercise loads before the store, including partial aliases.
// The pre-call buffer is the reference even where the ranges overlap.
#include <stdint.h>
#include <stdio.h>

extern void xor_neon(const uint8_t a[16], const uint8_t b[16], uint8_t out[16]);

int main(void) {
    uint8_t before[64], after[64];
    for (unsigned dst = 0; dst <= 48; ++dst) {
        for (unsigned i = 0; i < 64; ++i)
            before[i] = after[i] = (uint8_t)(i * 31 + i * i + 9);
        xor_neon(after + 1, after + 33, after + dst);
        for (unsigned i = 0; i < 64; ++i) {
            uint8_t want = before[i];
            if (i >= dst && i < dst + 16)
                want = before[1 + i - dst] ^ before[33 + i - dst];
            if (after[i] != want) {
                fprintf(stderr, "unexpected byte at %u for destination %u\n", i, dst);
                return 1;
            }
        }
    }
    puts("Checked 49 destination offsets with unaligned sources and preserved surrounding bytes");
    return 0;
}
