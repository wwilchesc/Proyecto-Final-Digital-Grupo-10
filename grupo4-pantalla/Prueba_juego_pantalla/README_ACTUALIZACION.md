# Prueba de consola FPGA — adaptación del HTML original

Actualizar sobre la carpeta `prueba_juego_teclado_FPGA` que ya funciona en la placa. No sustituir el RTL, el CST, el CPU ni el receptor UART. No se modifica el repositorio oficial.

## Cambios
- `firmware/retro.c`, `retro.h`: adaptación C del canvas 64×64 y reglas del HTML original incluido en `referencia/`.
- `firmware/main.c`: ejecuta la adaptación en FemtoRV32, lee el teclado MMIO, escribe las 4096 palabras RGB111 y publica con START/BUSY/DONE.
- `teclado.py`: WASD (J1), flechas o IJKL (J2), Enter/espacio (confirmación), P (pausa), Escape (pausa y luego regreso al menú). En modo individual ambas direcciones manejan el jugador único, como el HTML. En menú ambas pueden navegar como comodidad adicional.
- `Makefile`: usa `retro.c` en lugar del motor G5 anterior. Los archivos originales del G5 pueden permanecer en la carpeta: ya no se enlazan.

## Validación
`python3 sim/comparar_html.py` requiere `cc` y Node.js. Compara 300 imágenes con el HTML original y verifica paquetes independientes. Se ejecutó con éxito en el entorno de preparación. Los archivos C también se compilaron a objetos RV32I con Clang. Falta validar enlace completo con el compilador RISC-V local, simulación SoC y síntesis/placa del nuevo firmware.

## Aplicar y probar
Cerrar la ventana del teclado anterior. Descomprimir el ZIP dentro de la carpeta existente `prueba_juego_teclado_FPGA` (`unzip -o ... -d .`). No ejecutar `make fuentes` de nuevo si el CPU ya está importado. Ejecutar `touch Makefile firmware/retro.c firmware/retro.h firmware/main.c teclado.py`, `make sim`, `make syn`, `make config`, `make teclado PORT=/dev/ttyUSB1`. No se programa Flash.

## Alcance
Récords de sesión en RAM (cuatro categorías); no persistencia EEPROM. No incluye audio, botones externos, selección directa por números 1/2, atajo R ni pausa automática al perder foco del HTML. Se mantienen los dos pasos del menú, sprites, paleta, reglas, semilla y períodos nominales de 130/155 ms; el tiempo real incluye latencia de ejecución/publicación. La prueba de imágenes no acredita todas las secuencias posibles ni temporización en hardware.
