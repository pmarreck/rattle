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
    return 0;
}
