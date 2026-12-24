#include <inttypes.h>
#include <stdio.h>
#include <string.h>
typedef uint64_t U;
typedef struct {U x[11],d[8],sp;} Registers;
struct {Registers pre,post; U code,svcr;} observed;
typedef struct {const char *id; int cap; void (*fn)(void); const unsigned char *body,*expected; unsigned mask;} Test;
#include "caller.inc"
static void show(const char *tag,const Registers *s){
    printf(" %s_x19_29=",tag);
    for(int i=0;i<11;i++) printf("%016"PRIx64,s->x[i]);
    printf(" %s_d8_15=",tag);
    for(int i=0;i<8;i++) printf("%016"PRIx64,s->d[i]);
    printf(" %s_sp=%016"PRIx64,tag,(U)(s->sp-observed.pre.sp+131072));
}
int main(int argc, char **argv){
    if(argc!=3) return 2;
    int failed=0;
    for(size_t k=0;k<sizeof tests/sizeof *tests;k++){
        const Test *t=tests+k;
        if(memcmp(t->body,t->expected,1280) || ((uintptr_t)t->body&4095)!=0x4a8) return 3;
        memset(&observed,0,sizeof observed);
        Registers *a=&observed.pre,*b=&observed.post;
        for(int i=0;i<11;i++) a->x[i]=UINT64_C(1311768467463790320)+19+i;
        for(int i=0;i<8;i++) for(int j=0;j<8;j++) a->d[i]|=(U)((8+i)*8+j+1)<<(j*8);
        t->fn();
        unsigned m=0;
        for(int i=0;i<11;i++) if(a->x[i]!=b->x[i]) m|=1u<<i;
        for(int i=0;i<8;i++) if(a->d[i]!=b->d[i]) m|=1u<<(11+i);
        if(a->sp!=b->sp) m|=1u<<19;
        printf("id=%s cpu=Apple_M4_Max os=%s date=%s cap=%d result=%"PRIu64" svcr=%"PRIu64" changed=%05x",t->id,argv[1],argv[2],t->cap,observed.code,observed.svcr,m);
        show("pre",a); show("post",b); putchar('\n'); fflush(stdout);
        if(m!=t->mask || observed.code!=171 || observed.svcr) failed=1;
    }
    return failed;
}
