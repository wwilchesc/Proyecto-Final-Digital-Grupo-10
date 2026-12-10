# Cómo se conecta todo en la consola (Grupo 6)

Este documento explica **cómo lo conectamos nosotros**: un reloj, un procesador, un bus de direcciones y periféricos que se controlan leyendo y escribiendo posiciones de memoria. Está ordenado de lo más básico a lo más completo. No es una copia del código de cada grupo; el código fuente está referenciado al final de cada sección.

---

## 1. La idea en una frase

El procesador (FemtoRV32, RISC-V) no sabe nada de SPI, I2C, I2S ni de paneles. Solo hace lecturas y escrituras en direcciones de 32 bits. Cada periférico es un bloque de hardware que **responde en una dirección** y **traduce** esas lecturas y escrituras a las señales de su protocolo (SPI, I2C, I2S, señales del panel).

```
            ┌─────────────────────── FPGA (un solo reloj de 27 MHz) ───────────────────────┐
            │                                                                             │
            │  FemtoRV32 ──bus (mem_addr, mem_wdata, mem_wmask, mem_rstrb)──┐             │
            │                                                               │             │
            │                                       chip_select (mem_addr[31:16])        │
            │                                       │                                     │
            │   cs[6] RAM 0x0000_0000 ◄─────────────┤                                     │
            │   cs[0] UART 0x0040_0000 ◄────────────┤                                     │
            │   cs[1] GPIO 0x0041_0000 ◄────────────┤                                     │
            │   cs[2] Mult 0x0042_0000 ◄────────────┤                                     │
            │   cs[3] Joystick 0x0043_0000 ◄────────┤──► MCP3008 (SPI) ◄── 2 joysticks    │
            │   cs[5] EEPROM I2C 0x0046_0000 ◄──────┤──► 24LC256 (I2C)  ◄── récords        │
            │   cs[4] Audio I2S 0x0047_0000 ◄───────┤──► MAX98357A ──► parlante            │
            │   cs[7] Framebuffer 0x0048_0000 ◄─────┤──► panel HUB75 64×64                │
            │                                                                             │
            └─────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. El reloj: un oscilador, muchos divisores

**Hay un solo reloj: 27 MHz** (pin 52 de la Tang Nano 9K). No usamos PLL. Todo el SoC, el procesador y todos los periféricos trabajan en el mismo dominio síncrono. Para obtener velocidades más lentas, **cada periférico tiene su propio contador (divisor)** que genera un pulso cada cierto número de ciclos.

| Qué | Cómo se obtiene | Velocidad resultante |
|---|---|---|
| Procesador y bus | El reloj de 27 MHz directamente | 27 MHz |
| Reset de encendido | Contador de 16 bits que sube hasta llenarse (`top.v`) | 2^16 ciclos ≈ 2,4 ms |
| UART (consola, Lab 4) | Divisor `27 MHz / 57600 / 16 = 29` (`uart.v`) | ≈ 58 190 baudios (≈1 % sobre 57 600) |
| I2C de la EEPROM (Grupo 1) | `SCL = f_clk / (4 · (CLK_DIV + 1))`, con `CLK_DIV = 67` | 27 MHz / 272 ≈ **99,3 kHz** |
| SPI del joystick (MCP3008, Grupo 2) | `SCK = f_clk / (2 · CLKDIV)`, con `CLKDIV = 10` por reset | 27 MHz / 20 = **1,35 MHz** |
| I2S del audio (Grupo 3) | Divisor de 20 para BCLK | BCLK **1,35 MHz**, LRCK 42,1875 kHz (32 BCLK por trama) |
| Panel HUB75 (Grupo 4) | Barrido por filas y planos de bits con un temporizador (`timer == t_limit`) | Refresco del panel dependiente del temporizador de `hub75_datapath.v` |
| Cuadro de juego (Grupo 6) | Bucle de retardo por software (`FRAME_DELAY_LOOPS`) | **No tiene reloj real**: es un valor provisional a calibrar en placa |

**Lo que hay que entender:** el procesador no tiene un reloj "lento" propio. Un periférico lento es un periférico que cuenta ciclos del reloj rápido y cambia su señal cada N ciclos. Por eso el firmware de I2C tiene que escribir `CLK_DIV` (la cuenta del divisor) al arrancar: el valor de reset estaba calculado para 50 MHz.

**Punto débil a reconocer:** el juego no tiene temporizador por hardware. La velocidad del juego depende de un bucle vacío. Lo robusto sería un temporizador en el SoC; queda como mejora.

---

## 3. El bus y el decodificador de direcciones

- El procesador entrega una dirección de 32 bits (`mem_addr`), el dato a escribir (`mem_wdata`), una máscara de bytes para escribir (`mem_wmask`) y una señal de lectura (`mem_rstrb`).
- `chip_select.v` mira **los 16 bits altos** (`mem_addr[31:16]`) y activa una sola señal `cs[i]` según la dirección base de cada periférico.
- En lectura, el mismo módulo usa un multiplexor para devolver al procesador el dato del periférico seleccionado.
- Cada periférico usa los **bits bajos** de la dirección para elegir su registro (por ejemplo `addr[4:0]` para 32 bytes).
- **Si la dirección no está asignada, cae en la RAM.** Este fue el riesgo más grande de la integración: si el programa escribe en `0x0046_0000` y no hay decodificación, escribe en la RAM sin ningún error y el programa cree que habló con la EEPROM.

Archivos: `grupo6-inicio-integracion/soc/chip_select.v`, `soc/SOC.v`.

---

## 4. Mapa de memoria completo

| `cs` | Dirección base | Periférico | Grupo | Archivo RTL principal | Uso en el juego |
|---|---|---|---|---|---|
| `cs[6]` | `0x0000_0000` | RAM 32 KB (código, datos, pila) | 6 (Lab 4) | `soc/cores/memory/Memory.v` | Sí |
| `cs[0]` | `0x0040_0000` | UART | 6 (Lab 4) | `soc/cores/uart/perip_uart.v` | No (reservado para depuración) |
| `cs[1]` | `0x0041_0000` | GPIO: LEDs y botones S1/S2 | 6 (Lab 4) | `rtl/perip_gpio.v` | Solo LEDs |
| `cs[2]` | `0x0042_0000` | Multiplicador | 6 (Lab 4) | `soc/cores/mult/perip_mult.v` | No |
| `cs[3]` | `0x0043_0000` | Joystick MCP3008 (2 joysticks) | 2 | `rtl/perip_joystick.v` | Sí |
| `cs[5]` | `0x0046_0000` | EEPROM I2C 24LC256 (récords) | 1 | `grupo1-memoria-externa/integracion/rtl/perip_i2c.v` | Sí (solo récords) |
| `cs[4]` | `0x0047_0000` | Audio I2S (melodías y efectos) | 3 | `rtl/perip_audio.v`, `perip_i2s_core.v` | Sí |
| `cs[7]` | `0x0048_0000` | Framebuffer del panel 64×64 | 4 | `rtl/perip_hub75.v`, `rtl/hub75/*.v` | Sí |
| `cs[8]` | `0x004C_0000` | Control del panel | 4 | — | Reservado, sin registros |

**Por qué hay huecos:** el procesador decodifica por bloques de 64 KB. Un bloque libre simplemente no se usa.

**Cambio de integración de esta sesión:** `cs[5]` estaba libre en `0x0045_0000`. Se asignó a la EEPROM en `0x0046_0000`, que es la dirección que el Grupo 1 usa en su RTL y en su driver de C.

**Conflicto que queda documentado:** el Grupo 1 proponía la Flash SPI en `0x0042_0000`, que choca con el multiplicador del Lab 4. La Flash **no se integró**: el juego solo necesita guardar récords, y eso lo resuelve la EEPROM I2C.

---

## 5. Periféricos, de lo más básico a lo más completo

### 5.1 GPIO: LEDs y botones (`0x0041_0000`)

- **Qué es:** el periférico más simple. Un registro de salida para los LEDs y uno de entrada para los botones.
- **Registros:** `+0x04` LEDS (escritura), `+0x08` BOTONES (lectura: bit 0 = S1, bit 1 = S2).
- **Pines:** LEDs en 10, 11, 13, 14, 15, 16 (activos en bajo, por eso `top.v` invierte la salida). Botones en 3 y 4 (activos en bajo, también invertidos).
- **Reloj:** no usa divisores; escribe en el mismo ciclo del bus.
- **Archivos:** `rtl/perip_gpio.v`, `soc/top.v`, `soc/top.cst`.

### 5.2 UART (`0x0040_0000`)

- **Qué es:** canal serie con el puente USB de la placa (BL702). Sirve para depurar desde la PC.
- **Pines:** TX en 17, RX en 18.
- **Reloj:** el divisor de baudios se calcula a partir de `clk_freq = 27 000 000` y `baud = 57 600` (`uart.v`).
- **Estado en el juego:** presente en el SoC, pero el firmware no la usa.

### 5.3 Multiplicador (`0x0042_0000`)

- **Qué es:** periférico heredado del Lab 4. Hace multiplicaciones por hardware.
- **Estado:** presente en el SoC, sin uso en el firmware. Su dirección es la que el Grupo 1 quería para la Flash.

### 5.4 Joystick MCP3008 (`0x0043_0000`) — Grupo 2

- **Qué es:** el ADC MCP3008 de 8 canales se habla por **SPI**. Como el procesador no habla SPI, el periférico hace la transacción completa solo y deja el resultado en registros.
- **Por qué SPI y no un pin analógico:** la FPGA no tiene conversor analógico; el MCP3008 convierte las dos palancas (X, Y) de cada joystick a 10 bits.
- **Canales:** CH0 = X del joystick 1, CH1 = Y del joystick 1, CH2 = X del joystick 2, CH3 = Y del joystick 2.
- **Pines SPI:** `mcp_cs_n` 54, `mcp_sck` 55, `mcp_mosi` 56, `mcp_miso` 57. Los pulsadores de los joysticks en 48 y 49 (activos en bajo).
- **Registros:** `+0x00` CTRL (bit 0 = ENABLE, activa el barrido continuo), `+0x08` J1_X, `+0x0C` J1_Y, `+0x10` J2_X, `+0x14` J2_Y, `+0x18` botones, `+0x1C` CLKDIV.
- **Reloj:** SCK = 27 MHz / (2 · CLKDIV). Con `CLKDIV = 10` por reset → 1,35 MHz. El divisor es programable.
- **Archivos:** `rtl/perip_joystick.v`, `grupo6-inicio-integracion/soc/firmware/main.c` (función `read_joysticks`).

### 5.5 Audio I2S (`0x0047_0000`) — Grupo 3

- **Qué es:** un transmisor I2S que saca muestras PCM de 16 bits hacia el amplificador MAX98357A. Las melodías están guardadas en una ROM dentro de la FPGA (`pacman_songs.mem`).
- **Idea clave:** el procesador no envía audio muestra a muestra. Solo escribe **un número de canción** en un registro, y el hardware toca la melodía sola. Así el firmware no pierde tiempo en el sonido.
- **Registro:** `0x0047_0000` con bits 3:0 = ID de sonido, bit 4 = play, bit 5 = loop, bit 6 = stop. Lectura: bit 1 = "sonando".
- **Reloj:** BCLK = 27 MHz / 20 = 1,35 MHz. LRCK = BCLK / 32 = 42,1875 kHz.
- **Pines:** BCLK en 38, LRCK en 36, DIN en 37. (El BCLK original era el 35, que es la fila D del panel; por eso se movió.)
- **Archivos:** `rtl/perip_audio.v`, `rtl/perip_i2s_core.v`, `rtl/song_rom_audio.v`.

### 5.6 Panel HUB75 64×64 (`0x0048_0000`) — Grupo 4

- **Qué es:** el panel es un arreglo de LEDs que se refresca fila por fila. La FPGA tiene que **barrer** el panel continuamente; el procesador solo tiene que **escribir la imagen** en una memoria.
- **Framebuffer:** 4096 píxeles. Cada escritura del procesador es una palabra de 32 bits; solo importan los 3 bits bajos, que son el color `{R,G,B}`. La dirección del píxel es `y·64 + x`. Por eso `perip_hub75.v` usa `addr[13:2]` como índice.
- **Escritura desde C:** `present()` en `main.c` copia los 4096 píxeles del cuadro en `0x0048_0000` en cada paso del juego.
- **Barrido:** `hub75_panel.v` lee dos filas a la vez (mitad superior e inferior), y cada color se muestra en **planos de bits** con un temporizador. Así un bit de brillo más alto se mantiene encendido más tiempo.
- **Pines:** R1, G1, B1 = 25, 26, 27; R2, G2, B2 = 28, 29, 30; filas A–E = 33, 34, 40, 35, 41; CLK = 42; LAT = 51; OE = 53.
- **Nivel:** el panel necesita 5 V en su lógica y un adaptador de nivel. Las salidas de la FPGA son 3,3 V.
- **Archivos:** `rtl/perip_hub75.v`, `rtl/hub75/hub75_panel.v`, `hub75_control.v`, `hub75_datapath.v`, `hub75_fb.v`.

### 5.7 EEPROM I2C 24LC256 (`0x0046_0000`) — Grupo 1, solo récords

Esta es la memoria externa. Se usa **solo** para guardar los récords. No se guardan nombres ni iniciales: no hay teclado en la consola.

**Qué guardamos:**

| Dato | Tamaño | Dirección en la EEPROM |
|---|---|---|
| Récord de PAC-MAN (el mayor puntaje de J1 o J2 en ese juego) | 2 bytes, little-endian | 0x0000, 0x0001 |
| Récord de Snake (el mayor puntaje de J1 o J2 en ese juego) | 2 bytes, little-endian | 0x0002, 0x0003 |

Una EEPROM nueva tiene todos los bytes en `0xFF`. El firmware interpreta `0xFFFF` como "sin récord" y lo toma como 0.

**Protocolo I2C:**

- **Dos líneas, SCL y SDA, de drenador abierto.** La FPGA nunca pone un 1 en la línea: solo puede bajarla (0) o soltarla. El 1 lo pone una resistencia **externa** de pull-up de 4,7 kΩ a 3,3 V. Por eso son obligatorias las dos resistencias.
- **Dirección del chip:** `0x50` (A0, A1, A2 a GND). En el bus, el byte de dirección es `0xA0` para escribir y `0xA1` para leer.
- **Escritura:** START → dirección + W → 2 bytes de dirección interna (alto, bajo) → dato → STOP. Después el chip tarda hasta 5 ms en grabar; el firmware espera a que responda ACK.
- **Lectura aleatoria:** START → dirección + W → dirección interna → START repetido → dirección + R → dato con NACK → STOP.
- **Pines:** SCL = 31, SDA = 32 (`top.cst`).

**Registros del periférico (`perip_i2c.v`):**

| Desplazamiento | Registro | Función |
|---|---|---|
| `0x00` | CONTROL | Escritura: bit 0 START, bit 1 STOP, bit 2 WRITE, bit 3 READ, bit 4 NACK. Cada escritura es **una sola orden**. |
| `0x04` | TX_DATA | Byte a enviar |
| `0x08` | RX_DATA | Byte recibido |
| `0x0C` | STATUS | bit 0 BUSY, bit 1 ACK_IN (0 = el chip respondió), bit 2 DONE |
| `0x10` | CLK_DIV | Divisor de SCL. Reset 124 (pensado para 50 MHz). El firmware escribe **67** para 99,3 kHz con 27 MHz. |

**Cómo funciona por dentro (sin entrar al código):**

- `perip_i2c.v` junta los registros, el control y el datapath.
- `i2c_control.v` es la máquina de estados: genera START, STOP y los 9 bits de cada byte (8 de datos y 1 de ACK), en 4 cuartos por bit.
- `i2c_datapath.v` tiene el divisor de SCL, el registro de desplazamiento y los sincronizadores de SCL y SDA. El sincronizador es el que permite que la FPGA **espere** si el chip estira el reloj.
- El núcleo tiene el mismo contrato de bus que los demás periféricos: el dato leído aparece un ciclo después, y las escrituras se ignoran mientras BUSY = 1.

**Cómo lo usa el firmware (`main.c`):**

1. Al arrancar, escribe `CLK_DIV = 67` y **sondea una vez** si el chip responde (`ee_wait_ack(1)`).
2. Si responde, lee los 4 bytes y pone `console.records[0]` y `[1]`.
3. Cada paso del juego compara los récords con los últimos guardados. **Solo si cambió uno**, lo escribe en la EEPROM.
4. Si no hay chip, el juego arranca igual con los récords en RAM, y no vuelve a intentar escribir.

**Por qué las esperas son acotadas:** el driver original del Grupo 1 (`i2c_eeprom.h`, `eeprom_write`) espera el ACK sin límite. Si la EEPROM no está conectada, el programa se queda atrapado en ese bucle para siempre. Por eso `main.c` tiene su propia versión con límite de intentos.

**Archivos:** `grupo1-memoria-externa/integracion/rtl/perip_i2c.v`, `i2c_control.v`, `i2c_datapath.v`; `grupo1-memoria-externa/integracion/firmware/i2c_eeprom.h`; `grupo6-inicio-integracion/soc/firmware/main.c`.

---

## 6. Recorrido completo de un récord (de principio a fin)

1. **Arranque:** el reset de encendido dura 2^16 ciclos. Luego el procesador empieza en la RAM (`0x0000_0000`).
2. **Inicialización:** `main.c` activa el joystick (`JOY_CTRL = 1`), inicializa el juego y llama a `records_load()`.
3. **Lectura del récord:** `records_load()` escribe `CLK_DIV = 67` en `0x0046_0010`, envía la dirección del chip por `TX_DATA` y ordena START en `CONTROL`. Luego sondea `STATUS` hasta que BUSY sea 0 y lee `ACK_IN`. Si hay ACK, lee los bytes 0 a 3.
4. **Juego:** cada paso lee los joysticks en `0x0043_0000`, avanza la lógica del juego y dibuja en RAM.
5. **Fin de partida:** `set_result()` (en el motor del Grupo 5) actualiza `console.records` si el puntaje supera el récord.
6. **Grabación:** en el siguiente paso, `records_save_if_changed()` detecta el cambio y escribe el valor en la EEPROM byte por byte, esperando el ACK de cada escritura.
7. **Dibujo:** `present()` copia el cuadro al framebuffer `0x0048_0000`, y el barrido lo muestra en el panel.

Al apagar y encender, el paso 3 lee el récord guardado.

---

## 7. Decisiones de integración (y por qué)

| Decisión | Razón |
|---|---|
| Un solo reloj de 27 MHz, sin PLL | Simplicidad. Todos los divisores se hacen con contadores. |
| Decodificación por `mem_addr[31:16]` | Bloques de 64 KB, legibles y fáciles de depurar. |
| Periféricos con el mismo contrato de bus | Permite integrar sin cambiar cada módulo (contrato definido en el README del proyecto). |
| Joystick por SPI con MCP3008 | La FPGA no tiene ADC. El MCP3008 da 10 bits por canal. |
| Audio por ID de canción | El procesador no gasta tiempo en muestras. |
| EEPROM I2C (no Flash SPI) para récords | Un I2C con dos cables resuelve el problema sin tocar la configuración de la placa (la Flash está en los pines MSPI). |
| Récord por juego, máximo de J1 o J2 | Así lo ya implementaba el motor del Grupo 5 (`services.c`). Solo se agregó la persistencia. |
| Esperas acotadas al grabar | La consola debe arrancar aunque no haya memoria conectada. |

---

## 8. Cómo se verificó

| Prueba | Qué comprueba | Resultado |
|---|---|---|
| `make firmware` | Compila `main.c` y el motor del Grupo 5 con el toolchain RISC-V | OK, 15 015 bytes (límite 32 768) |
| `make sim` | El SoC arranca, dibuja un cuadro y el framebuffer recibe 4096 escrituras | PASS |
| `make sim-eeprom` | Con la EEPROM del Grupo 1 conectada: el firmware lee los 4 bytes de récord, el chip responde ACK y el contenido no cambia | PASS |
| `make syn` | Síntesis, place & route y generación de `build/top.fs` para GW1NR-9 | OK. Fmax 56 MHz frente a 27 MHz |
| Validador de pines (`validar_pines.py`) | Revisa `top.cst` | 0 errores; 15 avisos de bancos y redes compartidas |

**Hallazgo importante de la simulación (vale para el curso):** al principio la simulación fallaba y el firmware se quedaba esperando el bus I2C. La causa no estaba en el firmware: el paso de Yosys que aplana el diseño para Icarus convertía las líneas de drenador abierto (`z`) en `0`, así que la simulación veía el bus siempre bajo. La síntesis real no tenía el problema. Se corrigió agregando el pase `tribuf` a ese paso del Makefile.

**Lo que NO está probado todavía:**

- **La escritura de un récord nuevo.** La simulación lee los récords pero no llega a terminar una partida. Esa parte solo se comprobará cuando se juegue con la EEPROM conectada.
- **La EEPROM física.** Falta cablearla en la protoboard (pines 31 y 32, pull-ups de 4,7 kΩ). Hasta entonces el juego corre sin récord guardado.
- **La placa.** Falta programar `build/top.fs` y verificar el barrido del panel, el audio y el joystick con el bitstream nuevo.
- **La velocidad del juego.** `FRAME_DELAY_LOOPS` es provisional y hay que calibrarlo en la placa.

---

## 9. Archivos tocados en la integración de la EEPROM

| Archivo | Cambio |
|---|---|
| `soc/chip_select.v` | `cs[5]` pasa de `0x0045_0000` (libre) a `0x0046_0000` (EEPROM) |
| `soc/SOC.v` | Puertos `inout i2c_scl`, `i2c_sda`; instancia `perip_i2c`; `chip5_dout` conectado |
| `soc/top.v` | Puertos `inout i2c_scl`, `i2c_sda` hacia el SoC |
| `soc/top.cst` | Pines 31 (SCL) y 32 (SDA), `LVCMOS33`, pull-up interno además del externo |
| `soc/Makefile` | Agrega los RTL del Grupo 1; pase `tribuf` en el aplanado; nuevo destino `sim-eeprom` |
| `soc/firmware/build_firmware.sh` | Agrega `-I` a la carpeta de `i2c_eeprom.h` del Grupo 1 |
| `soc/firmware/main.c` | `records_load()` y `records_save_if_changed()`, con esperas acotadas |
| `soc/sim/SOC_tb_juego.v` | Pull-ups del bus I2C en la simulación |
| `soc/sim/SOC_tb_eeprom.v` | **Nuevo.** Prueba con la EEPROM conectada |
| `docs/integracion-soc.md` | Tabla de `cs` y sección 4.6 actualizadas |

---

## 10. Pendientes

1. Cablear la EEPROM en la protoboard (ver `grupo1-memoria-externa/integracion/README.md`, sección 5).
2. Programar la Tang Nano 9K con `build/top.fs` y verificar el arranque.
3. Jugar una partida con la EEPROM conectada y comprobar que el récord sobrevive al apagar.
4. Calibrar `FRAME_DELAY_LOOPS` en la placa, o reemplazarlo por un temporizador por hardware.
5. Confirmar que el montaje no usa la LCD integrada (los pines 31 y 32 son la misma red RGBINIT).
