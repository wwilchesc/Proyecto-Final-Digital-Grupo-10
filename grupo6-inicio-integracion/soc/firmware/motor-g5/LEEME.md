# Motor de juego (copia del Grupo 5)

## De dónde viene

Esta carpeta es una **copia** de `grupo5-juego-menu/firmware/` tomada del commit `e537320`
("fix(grupo5): actualizar textos de pantalla para joysticks"). No se copió `demo_host.c`,
que es una prueba para PC y no se usa en la consola.

El build del SoC (`soc/Makefile` y `soc/firmware/build_firmware.sh`) compila **esta copia**,
no la carpeta del grupo 5. Así, los cambios hechos aquí no modifican el código de otro grupo.

## Cambios respecto al original

Lógica de los fantasmas de PAC-MAN (`maze.c`, `draw.c`):

- Con **1 jugador** hay **1 fantasma**. Con **2 jugadores** hay **2 fantasmas**.
- Cada fantasma persigue a **su** jugador: el fantasma 0 a J1 y el fantasma 1 a J2.
  Antes el fantasma 1 se asignaba con `pac[g % players]`, que con un jugador hacía que
  los dos fantasmas persiguieran a J1.
- La colisión, el movimiento y el dibujo solo consideran los fantasmas que existen.
- Al iniciar no se borra el punto bajo el fantasma 2 cuando hay un solo jugador.

Menú (`console.c`, función `console_step`):

- Con la pantalla girada, la palanca arriba o abajo elige el juego (`DIR_RIGHT` = Snake,
  `DIR_LEFT` = PAC-MAN, en coordenadas del juego). Izquierda o derecha elige el número de
  jugadores (`DIR_UP` = 1, `DIR_DOWN` = 2). El original usaba los ejes al revés.

## Cómo actualizar desde el grupo 5

Si el grupo 5 cambia su motor, hay que volver a copiar los archivos y **volver a aplicar
los cambios de la lista anterior**, porque la copia ya no es igual al original.

Para ver qué cambió frente al original (desde la raíz del repositorio), archivo por archivo:

```
git show e537320:grupo5-juego-menu/firmware/maze.c | diff - grupo6-inicio-integracion/soc/firmware/motor-g5/maze.c
git show e537320:grupo5-juego-menu/firmware/draw.c | diff - grupo6-inicio-integracion/soc/firmware/motor-g5/draw.c
```
