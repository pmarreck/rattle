#include <stdint.h>
#include <stdio.h>

extern uint32_t storage_entry(uint64_t q, uint64_t gap);
extern uint32_t storage_changed(uint64_t q, uint64_t gap);
extern uint32_t storage_probe(uint64_t q, uint64_t gap, uintptr_t samples[2], uint8_t snap[32]);
extern uint32_t storage_probe_changed(uint64_t q, uint64_t gap, uintptr_t samples[2], uint8_t snap[32]);

static int verify_one(int changed, uint64_t q, uint64_t gap) {
    uintptr_t sp[2] = {0, 0};
    uint8_t snap[32];
    for (int i = 0; i < 32; ++i) snap[i] = 0;
    uint32_t direct = changed ? storage_changed(q, gap) : storage_entry(q, gap);
    uint32_t probed = changed ? storage_probe_changed(q, gap, sp, snap)
                              : storage_probe(q, gap, sp, snap);
    uint32_t want;
    int wrote_local = 0;
    if (q == 0) want = 256u;
    else if (q == 1) want = 257u;
    else if (gap < 16) want = 258u;
    else { want = changed ? 4u : 3u; wrote_local = 1; }
    if (direct != want || probed != want || !sp[0] || sp[0] % 16 != 0 || sp[0] != sp[1]) {
        fprintf(stderr, "storage mismatch changed=%d q=%llu gap=%llu want=%u direct=%u probed=%u\n",
                changed, (unsigned long long)q, (unsigned long long)gap, want, direct, probed);
        return 1;
    }
    /* snap[0..31] captures [sp-32, sp). Depth 16 is snap[16]. */
    for (int i = 0; i < 32; ++i) {
        uint8_t expected = (wrote_local && i == 16) ? (uint8_t)want : 0xa5u;
        if (snap[i] != expected) {
            fprintf(stderr, "stack byte mismatch changed=%d q=%llu gap=%llu idx=%d want=%u got=%u\n",
                    changed, (unsigned long long)q, (unsigned long long)gap, i, expected, snap[i]);
            return 1;
        }
    }
    return 0;
}

int main(void) {
    const uint64_t quotas[] = {0, 1, 2, 3, 255, UINT64_MAX};
    const uint64_t gaps[] = {0, 1, 15, 16, 17, 128, UINT64_MAX};
    int count = 0;
    for (int changed = 0; changed < 2; ++changed) {
        for (size_t qi = 0; qi < sizeof(quotas) / sizeof(quotas[0]); ++qi) {
            for (size_t gi = 0; gi < sizeof(gaps) / sizeof(gaps[0]); ++gi) {
                if (verify_one(changed, quotas[qi], gaps[gi])) return 1;
                ++count;
            }
        }
    }
    printf("%d ARM64 live-byte cases checked (Q=0->256, Q=1->257, gap<16->258 with 0 stack writes; funded->3/4 at depth 16 only).\n",
           count);
    return 0;
}
