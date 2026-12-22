// Prints how many instructions one call of an emitted program retires, by the
// processor's counter that macOS reads for a process. `run-native` links it with
// a program whose `_main` is renamed `_program`. The least of many samples is one
// that nothing interrupted for long.
#include <libproc.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/resource.h>
#include <unistd.h>

enum { CALLS = 2000, SAMPLES = 50 };

int program(void);
// One instruction. What a sample of it costs is the loop's part and the counter's.
int nothing(void);
__asm__(".p2align 2\n.globl _nothing\n_nothing: ret\n");

static uint64_t retired(void) {
  struct rusage_info_v4 info;
  if (proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&info) != 0) return 0;
  return info.ri_instructions;
}

static uint64_t least(int (*volatile call)(void)) {
  uint64_t best = UINT64_MAX;
  for (int sample = 0; sample < SAMPLES; sample++) {
    uint64_t before = retired();
    for (int i = 0; i < CALLS; i++) call();
    uint64_t spent = retired() - before;
    if (spent < best) best = spent;
  }
  return best;
}

int main(void) {
  uint64_t base = least(nothing), all = least(program);
  if (base == 0 || all <= base) return 1;
  printf("%llu\n", (unsigned long long)((all - base + CALLS / 2) / CALLS + 1));
  return 0;
}
