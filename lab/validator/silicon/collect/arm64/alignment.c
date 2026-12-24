// Confirm the same naturally aligned address using SP and a general register.
// The access is inside an allocated stack frame in all three cases.
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
extern int aligned(void), via_x9(void), via_sp(void);
static void fault(int sig){_exit(100+sig);}
int main(int argc,char **argv){
    signal(SIGBUS,fault);
    signal(SIGSEGV,fault);
    signal(SIGILL,fault);
    if(argc!=2)return 2;
    printf("SIGBUS=%d SIGSEGV=%d SIGILL=%d\n",SIGBUS,SIGSEGV,SIGILL);
    fflush(stdout);
    switch(atoi(argv[1])){
      case 0:return aligned();
      case 1:return via_x9();
      case 2:return via_sp();
      default:return 2;
    }
}
