# Conexión de periféricos a la Tang Nano 9K · Índice y tabla general

Guía para cablear cada periférico a la FPGA (GW1NR-9, QN88) y validar el cargue del bitstream.
Una hoja por periférico, con tabla de pines, diagrama y pasos de verificación:

| Hoja | Periférico | Grupo dueño del RTL | Pines |
|---|---|---|---|
| [01](01-pantalla-hub75.md) | Panel HUB75 64×64 | 4 | Fijos (no se cambian) |
| [02](02-joystick-mcp3008.md) | Dos joysticks KY-023 + MCP3008 | 2 | Propuestos |
| [03](03-eeprom-i2c.md) | EEPROM 24LC256 en protoboard | 1 | Propuestos |
| [04](04-audio-i2s.md) | Amplificador MAX98357A (I2S) | 3 | Propuestos (BCLK cambia) |
| [05](05-botones-leds-uart.md) | Botones S1/S2, LEDs, UART | 6 | Confirmados en `top.cst` |

## Estado de los pines

- **Confirmado:** está en `grupo6-inicio-integracion/soc/top.cst` y ya funciona con el panel del Grupo 4.
- **Propuesto:** pendiente de aprobación del equipo. Se valida con el script antes de cambiar `top.cst`.
- **Reubicar:** la pantalla se mueve a los pines propuestos (hoja 01). Joystick, EEPROM y audio no se mueven.

## Tabla general

| Señal (nombre en el top) | Pin | Periférico | Dirección | Nivel | Estado |
|---|---|---|---|---|---|
| `clk` | 52 | Reloj 27 MHz | entrada | 3,3 V | Confirmado |
| `btn[0]` | 4 | Botón S1 (ver hoja 05) | entrada, activo en bajo | 3,3 V declarado | Confirmado, verificar nivel |
| `btn[1]` | 3 | Botón S2 (ver hoja 05) | entrada, activo en bajo | 3,3 V declarado | Confirmado, verificar nivel |
| `led[0..5]` | 10, 11, 13, 14, 15, 16 | LEDs de la placa | salida, activo en bajo | 3,3 V | Confirmado |
| `uart_tx` | 17 | UART hacia el puente USB | salida | 3,3 V | Confirmado |
| `uart_rx` | 18 | UART desde el puente USB | entrada | 3,3 V | Confirmado |
| `hub_r1` | 25 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_g1` | 26 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_b1` | 27 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_r2` | 28 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_g2` | 29 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_b2` | 30 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_addr[0]` (A) | 33 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_addr[1]` (B) | 34 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_addr[2]` (C) | 40 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_addr[3]` (D) | 39 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_addr[4]` (E) | 63 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_clk` | 76 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_lat` | 77 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `hub_oe` | 53 | Panel HUB75 | salida | 3,3 V (panel con adaptador) | Reubicar (propuesto) |
| `mcp_cs_n` | 54 | MCP3008 (joystick) | salida | 3,3 V | Asignado por el Grupo 2 |
| `mcp_sck` | 55 | MCP3008 (joystick) | salida | 3,3 V | Asignado por el Grupo 2 |
| `mcp_mosi` | 56 | MCP3008 (joystick) | salida | 3,3 V | Asignado por el Grupo 2 |
| `mcp_miso` | 57 | MCP3008 (joystick) | entrada | 3,3 V | Asignado por el Grupo 2 |
| `joy_sw_n[0]` | 48 | Pulsador SW del joystick 1 | entrada, activo en bajo | 3,3 V | Asignado por el Grupo 2 |
| `joy_sw_n[1]` | 49 | Pulsador SW del joystick 2 | entrada, activo en bajo | 3,3 V | Asignado por el Grupo 2 |
| `i2c_scl` | 31 | EEPROM 24LC256 | bidireccional, drenador abierto | 3,3 V con pull-up | Propuesto |
| `i2c_sda` | 32 | EEPROM 24LC256 | bidireccional, drenador abierto | 3,3 V con pull-up | Propuesto |
| `bclk` | 38 | Audio I2S (BCLK) | salida | 3,3 V | Propuesto (cambia de 35) |
| `lrck` | 36 | Audio I2S (LRCK) | salida | 3,3 V | Propuesto |
| `sdin` | 37 | Audio I2S (DIN) | salida | 3,3 V | Propuesto |

**No se usan para periféricos:** pines 59 a 62 (flash de configuración de la placa). El esquemático los rotula como MSPI.

## Pines reservados de la placa

Según el esquemático oficial de la Tang Nano 9K, algunos pines comparten red con elementos de la placa:

| Pines | Red en la placa | Uso en este proyecto |
|---|---|---|
| 5 a 9 | JTAG y RECONFIG_N | No usar |
| 17, 18 | Puente UART con el BL702 | UART de la consola |
| 36 a 39 | Lector de tarjeta TF | Usado por el audio si no hay tarjeta TF |
| 47, 48, 49, 76, 77 | Redes de la LCD integrada (SPI) | El montaje no tiene LCD integrada: libres. Joystick usa 48 y 49; la pantalla usa 76 y 77 (propuesto) |
| 31, 32, 50, 63 | Red RGBINIT de la pantalla integrada | EEPROM usa 31 y 32 (verificar) |
| 54 a 57 | Red RGB de la pantalla integrada | Joystick (no hay LCD integrada en el montaje) |
| 59 a 62 | Flash de configuración (MSPI) | **No usar** |
| 68 a 75 | RGB / HDMI | No usar (HDMI con pull-up según el wiki de Sipeed) |
| 3, 4, 79 a 88 | Banco de 1,8 V | Botones; verificar nivel |

Fuente: [esquemático Tang Nano 9K (Sipeed)](https://dl.sipeed.com/fileList/TANG/Nano%209K/2_Schematic/Tang_nano_9K_3674_schematics.pdf). Las redes compartidas con la LCD o la tarjeta TF son válidas solo si esos elementos no se conectan.

## Antes de energizar

1. Validar las restricciones con el script (ver skill `validar-cargue-fpga`):
   ```
   python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py
   ```
2. Revisar con multímetro, sin energía: continuidad de cada señal y ningún cortocircuito con 5 V o GND.
3. Confirmar que la LCD integrada y la tarjeta TF no están conectadas.
4. Confirmar en la placa, en el header, que cada pin asignado sale al conector (el esquemático da las redes, no el número de pad).

## Pendientes de verificación

- Pin 12 del panel HUB75: el documento del Grupo 4 indica que la etiqueta es `NC` y no `D`, y pide no asignar la fila D hasta confirmarlo. La prueba `PRUEBA_2` del Grupo 4 funciona en placa con el pin 35 como D; hay que documentarlo.
- Botones: el esquemático rotula el pin 3 como `BUTTON_S1` y el 4 como `JTAG_SEL_S2`, al revés del `top.cst`. Verificar cuál es S1 físicamente.
- Bancos de 1,8 V (pines 3, 4): el `top.cst` los declara `LVCMOS33`. Verificar que la síntesis y la placa lo aceptan.
