#include <arm_neon.h>
void xor_neon(const uint8_t a[16], const uint8_t b[16], uint8_t out[16]) {
    vst1q_u8(out, veorq_u8(vld1q_u8(a), vld1q_u8(b)));
}
