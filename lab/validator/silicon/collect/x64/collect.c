#define _GNU_SOURCE
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stddef.h>
#include <inttypes.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/wait.h>
typedef uint64_t U;
typedef struct {U x[16],rip,flags; unsigned char ymm[512],mem[256];} State;
_Static_assert(sizeof(State)==912 && offsetof(State,mem)==656,"assembly layout");
State before,seed,result,*shared;
U host_rsp;
unsigned char arena[65536+256] __attribute__((aligned(4096)));
typedef struct {int reg; U value;} Assign;
typedef struct {
    const char *id,*form,*kind;
    void (*measure)(void);
    const unsigned char *pc,*next;
    unsigned flags;
    Assign values[6];
} Test;
#include "cases.inc"
static void bytes(const unsigned char *s,size_t n){
    static const char hex[]="0123456789abcdef";
    while(n--){unsigned c=*s++;putchar(hex[c>>4]);putchar(hex[c&15]);}
}
static void show(const char *tag,const State *s){
    printf(" %s_rip=%016"PRIx64" %s_x=",tag,s->rip,tag);
    for(int i=0;i<16;i++)printf("%016"PRIx64,s->x[i]);
    printf(" %s_flags=%04x %s_ymm=",tag,(unsigned)(s->flags&0x8d5),tag);
    bytes(s->ymm,512); printf(" %s_mem=",tag);bytes(s->mem,256);
}
int main(int argc,char **argv){
    if(argc!=4||!__builtin_cpu_supports("avx2"))return 2;
    cpu_set_t cpu;
    if(sched_getaffinity(0,sizeof cpu,&cpu))return 3;
    int index=0;while(index<CPU_SETSIZE&&!CPU_ISSET(index,&cpu))index++;
    if(index>=CPU_SETSIZE)return 4;
    CPU_ZERO(&cpu);CPU_SET(index,&cpu);
    if(sched_setaffinity(0,sizeof cpu,&cpu))return 5;
    shared=mmap(NULL,sizeof *shared,PROT_READ|PROT_WRITE,MAP_ANONYMOUS|MAP_SHARED,-1,0);
    if(shared==MAP_FAILED)return 6;
    unsigned char *win=arena+65536;
    for(size_t n=0;n<sizeof cases/sizeof *cases;n++){
        const Test *t=cases+n;
        for(int i=0;i<256;i++)win[i]=(73*i+17)&255;
        for(int i=0;i<16;i++)seed.x[i]=UINT64_C(0x514232cafe010000)+257*i;
        for(int i=0;i<512;i++)seed.ymm[i]=(57*i+23*(i/32)+0xa5)&255;
        seed.x[4]=(uintptr_t)(win+168);
        seed.x[5]=(uintptr_t)(win+208);
        seed.x[6]=13;
        seed.x[7]=(uintptr_t)(win+64);
        if(strstr(t->form,"ptr_u8")) seed.x[0]=(uintptr_t)(win+87);
        for(int i=0;t->values[i].reg>=0;i++) seed.x[t->values[i].reg]=t->values[i].value;
        seed.flags=t->flags|2;
        int terminating=!strcmp(t->kind,"exit");
        int code=-1;
        if(terminating){
            pid_t child=fork();
            if(child<0)return 7;
            if(!child){alarm(5);t->measure();_exit(3);}
            int status;
            if(waitpid(child,&status,0)!=child || !WIFEXITED(status)) return 8;
            before=*shared;
            code=WEXITSTATUS(status);
            if(code!=171)return 9;
        } else t->measure();
        size_t len=(uintptr_t)t->next-(uintptr_t)t->pc;
        if(len<1 || len>15 || before.rip!=(uintptr_t)t->pc)return 10;
        printf("id=%s form=%s bytes=",t->id,t->form);bytes(t->pc,len);
        printf(" win=%016"PRIxPTR" cpu=%s os=%s date=%s kind=%s",(uintptr_t)win,argv[1],argv[2],argv[3],t->kind);
        show("pre",&before);
        if(terminating)printf(" exit=%d",code);else show("post",&result);
        putchar('\n');
    }
    return fflush(stdout)!=0;
}
