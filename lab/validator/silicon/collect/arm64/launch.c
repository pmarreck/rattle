// Check vector length before using any fixed-size streaming capture slots.
#include <stdio.h>
#include <unistd.h>
int main(int argc, char **argv) {
    unsigned long svl;
    __asm__ volatile(".inst 0x04bf582b\n\tmov %0,x11" : "=r"(svl) : : "x11");
    if (argc < 2 || svl != 64) { fprintf(stderr,"Expected SVL=64\n"); return 2; }
    alarm(5);
    execv(argv[1], argv+1);
    perror("execv");
    return 2;
}
