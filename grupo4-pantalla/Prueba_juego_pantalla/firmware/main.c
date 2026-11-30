#include <stdint.h>
#include "retro.h"
#define MMIO(a) (*(volatile uint32_t *)(uintptr_t)(a))
#define KEYS MMIO(0x00400000u)
#define CYCLES MMIO(0x00400004u)
#define FB ((volatile uint32_t *)(uintptr_t)0x00480000u)
#define CONTROL MMIO(0x004c0000u)
#define STATUS MMIO(0x004c0004u)
#define BUSY 2u
#define DONE 4u
static uint8_t pixels[4096];
static void present(void){while(STATUS&BUSY){} retro_draw(pixels);for(unsigned i=0;i<4096;i++)FB[i]=pixels[i]&7u;CONTROL=3;while((STATUS&(BUSY|DONE))!=DONE){}}
int main(void){retro_init();present();for(;;){unsigned ms=retro_period_ms();uint32_t start=CYCLES;while((uint32_t)(CYCLES-start)<ms*27000u){} retro_input(KEYS);if(ms!=30&&retro_period_ms()!=30)retro_tick();present();}}
