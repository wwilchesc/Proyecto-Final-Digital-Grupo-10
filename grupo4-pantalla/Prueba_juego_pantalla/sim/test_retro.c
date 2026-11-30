#include "retro.h"
#include <stdio.h>
int main(void){unsigned k;char cmd;unsigned char pix[4096];retro_init();while(scanf(" %c %u",&cmd,&k)==2){if(cmd=='i')retro_input(k);else if(cmd=='t')retro_tick();else if(cmd=='r')retro_init();retro_draw(pix);fwrite(pix,1,sizeof pix,stdout);}return 0;}
