# Grupo 6 · Inicio (integración)

Une todo: procesador, memoria interna, bus, mapa de memoria, UART, pines y bitstream; secuencia de arranque de la consola.

## Integrantes

- Andres Felipe Sanchez Rodriguez
- Daniel Galeano Herrera
- Nirvana 
- Pablo

## Qué hace este grupo

_(Describir el periférico y su función dentro de la consola.)_

- Dispositivo(s): Tang Nano 9K, conversor USB-serie de la tarjeta (UART)
- Protocolo: Bus del FemtoRV32, MMIO y UART
- Dirección base en el mapa de memoria: `0x00_0000` BRAM · `0x40_0000` UART

## Tareas

- [ ] Montar el SoC base (FemtoRV32 + BRAM + UART)
- [ ] Mantener el mapa de memoria y el decodificador
- [ ] Asignar los pines (.cst)
- [ ] Definir la secuencia de arranque
- [ ] Integrar los módulos de cada grupo
- [ ] Generar el bitstream y probar en la placa

## Diseño

Caja negra, diagrama de bloques, mapa de memoria, flujos de arranque y del bucle, decodificación de botones, máquina de estados y estado de verificación: [docs/documento-de-integracion.md](docs/documento-de-integracion.md) (Anexo C).

## Registros

| Desplazamiento | Nombre | Acceso | Descripción |
| --- | --- | --- | --- |
| 0x00 | | | |

## Pines

| Señal | Pin FPGA | Conector | Nota |
| --- | --- | --- | --- |
| | | | |

## Simulación

Desde WSL, dentro de `soc/` (requiere oss-cad-suite y `riscv64-unknown-elf-gcc`):

```sh
make firmware                 # motor del Grupo 5 + main.c -> firmware.hex
make sim CICLOS=2000000       # debe imprimir PASS
make syn                      # genera build/top.fs
```

El testbench `sim/SOC_tb_juego.v` comprueba que el firmware escribe un cuadro completo en el framebuffer HUB75.

Detalles de la integración, mapa de memoria y decisiones en [docs/documento-de-integracion.md](docs/documento-de-integracion.md).

## Avances

| Fecha | Avance |
| --- | --- |
| 2026-11-17 | Primera integración: SoC del Lab 4 + panel HUB75 del Grupo 4 (framebuffer por MMIO en `0x480000`) + motor de juego del Grupo 5. Simulación PASS y síntesis OK (BSRAM 20/26). Pendiente la prueba física. |

## Pendientes y problemas

-
