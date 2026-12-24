// Apple M4 Max. Collect observations only. No ISA model or decoder is linked.
#include <inttypes.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef uint64_t U;
typedef struct {
    U x[31], sp, pc, nzcv, fpcr, fpsr, svcr, svl;
    unsigned char v[512], z[128], p[8], pad[8], mem[256];
} State;
_Static_assert(offsetof(State,v)==304 && offsetof(State,z)==816 &&
               offsetof(State,p)==944 && offsetof(State,mem)==960 && sizeof(State)==1216, "layout");
typedef struct {
    const char *id,*form;
    void (*measure)(State *,const State *);
    U a,b,flags,mask;
} Case;
#include "cases.inc"
static void bytes(const unsigned char *p,size_t n){
    static const char hex[]="0123456789abcdef";
    while(n--){unsigned b=*p++; putchar(hex[b>>4]); putchar(hex[b&15]);}
}
static U norm(U v,U base,U page){
    if(v-base<4096) return v-base+0x100000;
    if(v-(page-16384)<32768) return v-page+0x400000;
    return v;
}
static void show(const char *tag,const State *s,U base,U page){
    int sm=s->svcr&1;
    if(s->svl!=64 || s->x[18] || s->x[27]!=base+512 || (s->svcr&2)) {
        fprintf(stderr,"%s svl=%d x18nonzero=%d x27ok=%d svcr=%d\n",tag,(int)s->svl,s->x[18]!=0,s->x[27]==base+512,(int)s->svcr); exit(2);
    }
    printf(" %s_pc=%016"PRIx64" %s_sp=%016"PRIx64" %s_nzcv=%x %s_x=",
           tag,norm(s->pc,base,page),tag,norm(s->sp,base,page),tag,(unsigned)(s->nzcv>>28),tag);
    for(int i=0;i<31;i++) printf("%016"PRIx64,norm(s->x[i],base,page));
    printf(" %s_v=",tag); bytes(s->v,512);
    printf(" %s_sm=%d %s_z0=",tag,sm,tag); if(sm)bytes(s->z,64);else putchar('-');
    printf(" %s_z1=",tag); if(sm)bytes(s->z+64,64);else putchar('-');
    printf(" %s_p0=",tag); if(sm)bytes(s->p,8);else putchar('-');
    printf(" %s_mem=",tag);bytes(s->mem,256);
    printf(" %s_fpcr=%08x %s_fpsr=%08x %s_svcr=%x",tag,(unsigned)s->fpcr,
           tag,(unsigned)s->fpsr,tag,(unsigned)s->svcr);
}
int main(int argc,char **argv){
    if(argc!=4) return 2;
    for(size_t k=0;k<sizeof cases/sizeof *cases;k++){
        const Case *t=cases+k;
        State seed={0},s[2]={{0}};
        for(int i=0;i<31;i++) seed.x[i]=UINT64_C(0x514232cafe010000)+i*257;
        seed.x[0]=UINT64_C(0xfedcba9876543210);
        seed.x[1]=seed.x[7]=seed.x[10]=t->a;
        seed.x[2]=seed.x[8]=t->b;
        seed.nzcv=t->flags<<28;
        for(int i=0;i<512;i++)seed.v[i]=(i*57+0x9b+i/16*21)&255;
        for(int i=0;i<128;i++)seed.z[i]=(i*43+0xb1+i/64*27)&255;
        memcpy(seed.p,&t->mask,8);
        for(int i=0;i<256;i++)seed.mem[i]=(i*73+17)&255;
        t->measure(s,&seed);
        U base=s[0].sp-64,page=s[0].pc&~(U)4095;
        uint32_t word; memcpy(&word,(void *)(uintptr_t)s[0].pc,4);
        printf("id=%s form=di_%s word=%08x win=0000000000100000 svl=64 cpu=%s os=%s date=%s",
               t->id,t->form,word,argv[1],argv[2],argv[3]);
        show("pre",s,base,page); show("post",s+1,base,page);
        putchar('\n');
    }
    return fflush(stdout)!=0;
}
