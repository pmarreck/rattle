#include <stdint.h>
#include <stdio.h>

extern uint32_t scalar_entry(uint64_t budget);
extern uint32_t scalar_probe(uint64_t budget, uintptr_t samples[4]);

static int check(uint64_t budget) {
    uintptr_t sp[4] = {0};
    uint32_t result = scalar_probe(budget, sp);
    uint32_t want = budget < 32 ? 256 : ((42 ^ 1) ^ 1);
    uintptr_t depth = budget < 32 ? 0 : 32;
    if (result != want || scalar_entry(budget) != want ||
        !sp[0] || sp[0] % 16 || sp[0] != sp[2] || sp[0] != sp[3] ||
        sp[0] - sp[1] != depth) {
        fprintf(stderr, "unexpected scalar result or stack samples at budget %llu\n",
                (unsigned long long)budget);
        return 1;
    }
    return 0;
}

int main(void) {
    for (uint64_t n = 0; n < 256; ++n)
        if (check(n)) return 1;
    if (check(UINT64_MAX)) return 1;
    puts("257 budgets checked. Below 32 returned 256 at depth 0. Others returned 42 at depth 32. SP and FP restored.");
    // The proof also covers every decision-equivalent pair. Exercise
    // its explicit allowance map around all three metered frame charges.
    for (uint64_t limit = 0; limit <= 640; ++limit) {
        uint64_t allowance = limit < 288 ? 0 : limit - 288;
        if (scalar_entry(allowance) != (limit < 320 ? 256u : 42u)) {
            fprintf(stderr, "wrong result at metered limit %llu\n", (unsigned long long)limit);
            return 1;
        }
    }
    puts("641 paired limits checked, including 319 to 31 and 320 to 32.");
    return 0;
}
