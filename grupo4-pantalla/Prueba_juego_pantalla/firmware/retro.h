#ifndef RETRO_H
#define RETRO_H
#include <stdint.h>
enum { MENU, PLAY, END };
enum { PAC, SNAKE };
void retro_init(void);
void retro_input(uint32_t keys);
void retro_tick(void);
void retro_draw(uint8_t *pixels);
unsigned retro_period_ms(void);
#endif
