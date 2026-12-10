#ifndef UNAL_MENU_H
#define UNAL_MENU_H

#include <stdint.h>
#include "console.h"

/* Pantalla de arranque con el logo de la UNAL. f: 64x64 colores 0..7. */
void unal_draw_splash(uint8_t *f);
/* Menú principal. stick: Direction (0=arriba, 1=derecha, 2=abajo, 3=izquierda)
   del joystick 1, mostrado en la brújula de la barra superior. */
void unal_draw_menu(uint8_t *f, const Console *c, unsigned stick);
/* Resultado de partida con las opciones del joystick 1 (reemplaza la del Grupo 5). */
void unal_draw_result(uint8_t *f, const Console *c);

#endif
