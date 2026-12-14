# Informe de integración — Grupo 6 (consola en la Tang Nano 9K)

**Corte:** 13 de diciembre de 2026.
**Alcance:** integración de los periféricos de los grupos 1 a 5 en un único SoC RISC-V (FemtoRV32), el firmware que lo controla y el cableado físico de la consola.

---

## 1. Resumen

La consola integra en un solo SoC cinco periféricos (memoria EEPROM, joystick, audio, pantalla HUB75 y UART/GPIO del Lab 4) y un motor de juego (PAC-MAN y Snake, con menú). El SoC corre a 27 MHz con un solo reloj, sin PLL.

**Estado verificado:**

| Elemento | Verificación | Resultado |
|---|---|---|
| Simulación del juego (`make sim`) | Testbench con el firmware real | PASS: 4096 escrituras al framebuffer, 1039 píxeles no negros |
| Simulación de la EEPROM (`make sim-eeprom`) | Modelo 24LC256 del grupo 1 | PASS: 4 lecturas de récord, bytes 0x34 y 0x12 correctos, contenido intacto |
| Síntesis y place & route | `make -B syn` | Bitstream generado; ocupación: 3071 LUT4 (35 %), 21 de 26 BSRAM (80 %) |
| Validación de pines | `validar_pines.py` | 0 errores, 15 avisos (red compartida con LCD integrada, tarjeta TF y bancos de 1,8 V) |
| Prueba de lógica de fantasmas | Motor compilado para PC | PASS: con 1 jugador hay 1 fantasma; con 2, cada fantasma sigue a su jugador |
| Carga en placa | `openFPGALoader` | `CRC check: Success` en las cargas recientes |
| Visualización en placa | Revisión visual | Pantalla con los 8 colores, menú y PAC-MAN; movimiento correcto con la palanca de J1 |

**Pendiente de confirmar en placa:** guardado de récords en la EEPROM tras apagar y encender, audio con el parlante, y movimiento de J2.

---

## 2. Arquitectura del SoC

### 2.1 Reloj y reset

- Una sola fuente: oscilador de 27 MHz en el pin 52. No hay PLL.
- Reset de encendido: contador de 16 bits (2¹⁶ ciclos ≈ 2,4 ms) antes de liberar el procesador.
- Divisores derivados del reloj de 27 MHz:

| Señal | Cálculo | Frecuencia resultante |
|---|---|---|
| UART | 27 MHz / (57 600 × 16) = 29 | ≈ 58 190 baudios |
| SCL de la EEPROM (I2C) | 27 MHz / (4 × (67 + 1)) | ≈ 99,3 kHz |
| SCK del MCP3008 (SPI) | 27 MHz / (2 × 10) | 1,35 MHz |
| BCLK del audio (I2S) | 27 MHz / 20 | 1,35 MHz |
| LRCK del audio | BCLK / 32 | ≈ 42,19 kHz |
| CLK del panel HUB75 | Un pulso por píxel cada 6 ciclos (pulso alto de 2 ciclos) | ≈ 4,5 MHz |

### 2.2 Bus y decodificación

El procesador FemtoRV32 (RV32I) accede a periféricos por un bus MMIO con cuatro señales: `mem_addr`, `mem_wdata`, `mem_wmask` y `mem_rstrb`. El decodificador `chip_select.v` toma `mem_addr[31:16]` y activa una de nueve líneas `cs[8:0]`. Un multiplexor de lectura devuelve el dato del periférico seleccionado. Cualquier dirección no asignada cae en la RAM (`cs[6]`).

### 2.3 Mapa de memoria

| Región | Dirección | `cs` | Periférico | Origen |
|---|---|---|---|---|
| RAM | 0x0000_0000 | cs[6] | RAM de 32 KB (programa y datos) | Lab 4 |
| UART | 0x0040_0000 | cs[0] | UART | Lab 4 |
| GPIO | 0x0041_0000 | cs[1] | LEDs y botones | Lab 4 |
| Multiplicador | 0x0042_0000 | cs[2] | Multiplicador | Lab 4 |
| Joystick | 0x0043_0000 | cs[3] | MCP3008 por SPI (2 joysticks) | Grupo 2 |
| EEPROM | 0x0046_0000 | cs[5] | 24LC256 por I2C | Grupo 1 |
| Audio | 0x0047_0000 | cs[4] | I2S (MAX98357A) | Grupo 3 |
| Framebuffer | 0x0048_0000 | cs[7] | 64 × 64 píxeles, 3 bits por píxel | Grupo 4 |
| Control HUB75 | 0x004C_0000 | cs[8] | Reservado (sin uso) | Grupo 4 |

La memoria flash SPI del grupo 1 (`0x0042` en su propuesta) **no está integrada**: su región fue ocupada por el multiplicador del Lab 4 en esta consola. Se dejó fuera porque la consola solo necesita la EEPROM para récords.

---

## 3. Integración por periférico

Cada subsección responde a los puntos de integración de la guía: región y `cs`, registros, decodificación, semántica del handshake, pines y verificación.

### 3.1 Joystick (grupo 2, 0x0043_0000)

- **Hardware:** MCP3008 de 8 canales por SPI modo 0. Canal 0 = VRx J1, canal 1 = VRy J1, canal 2 = VRx J2, canal 3 = VRy J2. Los botones SW de J1 y J2 van a los pines 48 y 49.
- **Registros:** CTRL (+0x00, bit 0 = ENABLE), STATUS (+0x04), J1_X (+0x08), J1_Y (+0x0C), J2_X (+0x10), J2_Y (+0x14), BUTTONS (+0x18), CLKDIV (+0x1C).
- **Semántica:** el periférico barre los cuatro canales de forma continua mientras ENABLE = 1. El firmware lee la última muestra; no hay handshake por transacción. Los botones pasan por dos flip-flops de sincronización y se invierten.
- **Firmware:** lee los cuatro ejes de 10 bits (centro 512, zona muerta ±128). Para la pantalla girada, los ejes se giran 90 grados en `main.c` (`make_input`) antes de llegar al motor del juego.
- **Pines:** SCK 55, MOSI 56, MISO 57, CS 54; SW de J1 en 48 y de J2 en 49.
- **Verificación:** el movimiento de J1 coincide con lo que se ve en pantalla (confirmado en placa). J2 queda pendiente.

### 3.2 EEPROM I2C (grupo 1, 0x0046_0000)

- **Hardware:** 24LC256 (32 KB) en la dirección 0x50 (A0–A2 a GND). WP a GND para permitir escritura. Pull-ups externos de 4,7 kΩ a 3,3 V en SCL y SDA. VCC a 3,3 V con 100 nF.
- **Registros:** CONTROL, TX, RX, STATUS y CLK_DIV (perip_i2c del grupo 1, sin cambios).
- **Semántica:** START, dirección con bit de escritura o lectura, dos bytes de dirección, datos y ACK. La FSM del grupo 1 espera ACK después de cada byte.
- **Firmware:** se usan funciones con esperas acotadas (`ee_wait_ack`, 1 sondeo al arrancar y 500 al grabar). Si la EEPROM no responde, el juego arranca igual y los récords no se guardan. La versión original del grupo 1 esperaba ACK sin límite; se cambió para no bloquear la consola.
- **Qué se guarda:** dos récords de dos bytes cada uno: PAC-MAN en 0x0000 y Snake en 0x0002. Solo se escribe cuando el récord cambia.
- **Pines:** SCL 31, SDA 32 (LVCMOS33 con pull-up). Válido solo si la LCD integrada no está conectada, porque comparten red RGBINIT.
- **Verificación:** simulación PASS (4 lecturas, datos correctos, contenido intacto). Guardado y lectura tras apagar y encender: pendiente de confirmar en placa.

### 3.3 Audio I2S (grupo 3, 0x0047_0000)

- **Hardware:** MAX98357A. Entradas: LRCK, BCLK y DIN. Pines actuales: LRCK 36, BCLK 37, DIN 38.
- **Registro:** un solo registro de control (bits 3:0 = melodía, bit 4 = PLAY, bit 5 = LOOP, bit 6 = STOP; lectura bit 1 = reproduciendo).
- **Semántica:** el secuenciador lee una tabla de notas de la ROM `song_rom_audio.v`. Cada nota tiene semiperiodo y duración; 0xFFFFFFFF marca el fin. El firmware solo escribe el ID de la melodía; el resto lo hace el hardware.
- **Pines:** los pines 36 a 38 comparten red con el lector de tarjeta TF; válido solo si no hay tarjeta TF.
- **Verificación:** la síntesis incluye el periférico. Sonido en parlante: pendiente de confirmar.

### 3.4 Pantalla HUB75 64 × 64 (grupo 4, 0x0048_0000)

- **Hardware:** panel de 64 × 64 con barrido 1/32 (dos filas a la vez), 8 planos de bits (BCM) y una fuente de 5 V separada. Adaptador de nivel de 3,3 V a 5 V entre la FPGA y el panel. GND común.
- **Registros:** framebuffer de solo escritura. Cada píxel es una palabra en `0x0048_0000 + 4 × (y × 64 + x)`; los bits [2:0] son {R, G, B}. Un píxel con bit 1 se expande a 0xFF y uno con bit 0 a 0x00.
- **Semántica:** no hay handshake. El barrido lee el framebuffer de forma continua. El firmware dibuja un cuadro completo (4096 escrituras) y luego espera un tiempo fijo (`FRAME_DELAY_LOOPS`, sin calibrar).
- **Control del barrido:** una FSM de 11 estados (`hub75_control.v`) y un datapath con contadores de columna, fila y plano, y temporizador BCM de `8 × 2^plano` ciclos. El pulso de CLK se alargó a 2 ciclos para dar margen al panel.
- **Pines:** R1 25, G1 26, B1 27, R2 28, G2 29, B2 30; A 33, B 34, C 40, D 35, E 41; CLK 42, LAT 51, OE 53.
- **Verificación:** simulación PASS; en placa se ven los 8 colores, el menú y PAC-MAN. **Pendiente:** parpadeo y pixelado al conectar R1 al pin 25 (ver sección 6).

### 3.5 UART, GPIO y botones (Lab 4)

- **UART:** pines 17 (TX) y 18 (RX), por el puente USB de la placa, a 58 190 baudios.
- **GPIO:** LEDs en 10, 11, 13, 14, 15 y 16 (activos en bajo); botones S1 en 4 y S2 en 3 (activos en bajo, con pull-up).

---

## 4. Firmware y motor de juego

- **Compilación:** `riscv64-unknown-elf-gcc` con `-march=rv32i`, `-Os`, sin biblioteca estándar. El programa ocupa 15 071 bytes de los 32 768 de la RAM.
- **Motor del juego:** el motor del grupo 5 se copió a `soc/firmware/motor-g5/` (commit de origen `e537320`). Así se compila desde nuestra carpeta y los cambios no tocan el código de otro grupo. `motor-g5/LEEME.md` documenta el origen y cada cambio.
- **Cambios sobre el motor:**
  - *Fantasmas de PAC-MAN:* con 1 jugador hay 1 fantasma; con 2 jugadores hay 2, y cada uno sigue a su propio jugador.
  - *Menú:* la palanca arriba o abajo elige el juego; izquierda o derecha elige el número de jugadores.
- **Cambios sobre el firmware:** `present()` gira la imagen 90 grados para el montaje del panel; `make_input()` gira los ejes del joystick con la misma transformación.
- **Récords:** hoy hay un récord por juego, sin separar individual y colectivo. PAC-MAN usa la puntuación de equipo.

---

## 5. Pines de la consola (resumen de `top.cst`)

| Función | Pines |
|---|---|
| Reloj 27 MHz | 52 |
| Botones S1 / S2 | 4 / 3 |
| LEDs | 10, 11, 13, 14, 15, 16 |
| UART | 17 (TX), 18 (RX) |
| Pantalla color | 25, 26, 27, 28, 29, 30 |
| Pantalla filas A–E | 33, 34, 40, 35, 41 |
| Pantalla CLK / LAT / OE | 42 / 51 / 53 |
| Joystick MCP3008 | 54 (CS), 55 (SCK), 56 (MOSI), 57 (MISO) |
| Joystick botones J1 / J2 | 48 / 49 |
| EEPROM I2C | 31 (SCL), 32 (SDA) |
| Audio I2S | 36 (LRCK), 37 (BCLK), 38 (DIN) |

No se usan los pines 5 a 9 (JTAG), 59 a 62 (flash de configuración) ni 68 a 75 (HDMI).

---

## 6. Problemas conocidos y pendientes

1. **Pixelado y parpadeo con R1 en el pin 25.** Con el cable en el 25, la pantalla pixela; sin ese cable, la mitad superior se ve roja de forma constante. Se descartó el código (el mismo datapath funciona para G1 y B1). La causa más probable es eléctrica en esa línea. Próximo paso: bajar `DRIVE` de 8 a 4 en los pines del panel y, si no basta, agregar una resistencia de 100 a 220 Ω en serie.
2. **Récords:** falta confirmar en placa que el valor persiste tras apagar y encender. Falta separar los récords en individual y colectivo (cuatro en total).
3. **PAC-MAN multinivel:** no implementado.
4. **J2:** pendiente de prueba en partida de dos jugadores.
5. **Audio:** pendiente de confirmar sonido en el parlante con los pines nuevos.
6. **Retardo entre cuadros:** `FRAME_DELAY_LOOPS` es un valor de referencia sin calibrar.
7. **Documentación de pines:** la tabla de `docs/conexion-fpga/00-indice.md` tiene pines de la pantalla y del audio que no coinciden con `top.cst`. Se debe usar `top.cst`.
8. **Flash SPI del grupo 1:** no integrada.

---

## 7. Recomendaciones

1. Resolver el pixelado de R1 con el cambio de `DRIVE` y, si hace falta, con la resistencia en serie, antes de cerrar la integración de la pantalla.
2. Confirmar en placa el guardado de récords tras apagar y encender.
3. Calibrar `FRAME_DELAY_LOOPS` con un temporizador de hardware, para que la velocidad del juego no dependa de la carga del procesador.
4. Actualizar `00-indice.md` para que coincida con `top.cst`.

---

## 8. Procedimiento de carga

Ver `docs/cargar-fpga.md`: validación de pines, simulación, síntesis desde cero (`make -B syn`), conexión de la placa a WSL con `usbipd` y carga con `openFPGALoader`, con revisión del texto `CRC check: Success` en el log.
