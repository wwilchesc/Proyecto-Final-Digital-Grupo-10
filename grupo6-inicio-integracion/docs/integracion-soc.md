# Integración del SoC de la consola (Grupo 6)

Este documento explica cómo se comunica el procesador con los periféricos, qué direcciones y registros usa cada uno, qué protocolo habla cada periférico, cómo fluye el firmware y por qué se tomaron las decisiones de integración. Es la referencia para conectar y depurar la consola en la Tang Nano 9K.

Para los pines físicos, ver el índice de conexión: [conexion-fpga/00-indice.md](conexion-fpga/00-indice.md).

---

## 1. Visión general

```
                       ┌──────────────────────────────────────────┐
                       │                  SoC                     │
  Joysticks KY-023     │                                          │   Panel HUB75 64×64
  ──SW────────────────►│ joy_sw_n ─┐                              │
  ──VRx/VRy (MCP3008)──┤ MCP3008 ◄─┘ perip_joystick (0x0043_0000) │
                       │                                          │
  EEPROM 24LC256       │ i2c ─────── (no instanciado todavía)     │
  (protoboard)         │                                          │
                       │ FemtoRV32 ──► chip_select ──► periféricos│──► framebuffer (0x0048_0000) ──► panel
  MAX98357A ◄──I2S─────┤   (bus)         │                        │
                       │                 ├─ UART  (0x0040_0000)   │◄──► puente USB (BL702) ──► PC
  Botones S1/S2 ───────┤                 ├─ GPIO  (0x0041_0000)   │──► LEDs, botones S1/S2
                       │                 ├─ mult  (0x0042_0000)   │
                       │                 ├─ joy   (0x0043_0000)   │
                       │                 ├─ audio (0x0047_0000)   │──► I2S → MAX98357A
                       │                 └─ RAM   (0x0000_0000)   │   (programa y datos)
                       └──────────────────────────────────────────┘
```

El procesador es un **FemtoRV32** (RISC-V RV32I). No tiene sistema operativo: el firmware arranca desde la RAM y controla los periféricos por **entrada/salida mapeada en memoria** (MMIO). Un periférico se controla leyendo y escribiendo direcciones de memoria; no hay instrucciones especiales.

---

## 2. Bus y decodificación de direcciones

- El procesador entrega `mem_addr` (32 bits), `mem_wdata`, `mem_wmask` (escritura por bytes) y `mem_rstrb` (lectura).
- `chip_select.v` decodifica los **16 bits altos** de la dirección (`mem_addr[31:16]`) y activa una señal `cs[i]` por periférico.
- En lectura, `chip_select` también selecciona qué `chipN_dout` vuelve al procesador (multiplexor combinacional).
- Cada periférico usa los **bits bajos** de la dirección (`mem_addr[4:0]` o `[3:0]`) para elegir su registro.
- Cualquier dirección no asignada cae en la RAM (`cs[6]`), como en el Lab 4.

| `cs` | Dirección base | Periférico | Estado en la consola |
|---|---|---|---|
| `cs[6]` | `0x0000_0000` | RAM (32 KB, programa, datos y pila) | Activo |
| `cs[0]` | `0x0040_0000` | UART (Lab 4) | Activo (consola) |
| `cs[1]` | `0x0041_0000` | GPIO: LEDs y botones S1/S2 | Activo |
| `cs[2]` | `0x0042_0000` | Multiplicador (Lab 4) | Presente, sin uso en el firmware |
| `cs[3]` | `0x0043_0000` | Joystick MCP3008 (Grupo 2) | Integrado |
| `cs[4]` | `0x0047_0000` | Audio I2S (Grupo 3) | Integrado |
| `cs[5]` | `0x0046_0000` | EEPROM I2C 24LC256 (Grupo 1), solo récords | Integrado (antes libre en `0x0045_0000`) |
| `cs[7]` | `0x0048_0000` | Framebuffer HUB75 (Grupo 4) | Activo |
| `cs[8]` | `0x004C_0000` | Control de pantalla HUB75 | Reservado, sin registros |

**Decisión:** el audio del Grupo 3 usa `0x0047_0000`. En el `chip_select` del grupo 6 esa dirección estaba en `cs[4]` como "libre" en `0x0044_0000`; se reasignó a `0x0047_0000`, que es la dirección que el grupo 3 documenta. Así el firmware del grupo 3 y el del grupo 6 coinciden.

---

## 3. Mapa de memoria del programa

- **RAM:** 8192 palabras de 32 bits = 32 KB, desde `0x0000_0000` (`soc/cores/memory/Memory.v`).
- **Linker** (`firmware/linker.ld`): todo el programa (código, constantes, datos, pila) va en `RAM`, origen `0x0000_0000`, longitud 32 KB.
- **Carga del firmware:** `build_firmware.sh` convierte el ELF en `firmware.hex` (una palabra por línea, 8192 palabras). `Memory.v` lo carga con `$readmemh` al sintetizar. Si el programa pasa de 32 KB, el script falla.
- El firmware se compila con `riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -ffreestanding -nostdlib -Os`, con `-lgcc` para divisiones.

---

## 4. Periféricos: registros y protocolos

### 4.1 GPIO (`0x0041_0000`) — LEDs y botones

| Desplazamiento | Registro | Función |
|---|---|---|
| `+0x04` | LEDS | Escritura: estado de los LEDs (activos en bajo en la placa; `top.v` invierte) |
| `+0x08` | BOTONES | Lectura: S1 (bit 0) y S2 (bit 1) |

El firmware actual **no usa los botones S1/S2 para jugar**. Quedan disponibles para una función de sistema si se necesita.

### 4.2 Joystick (`0x0043_0000`) — Grupo 2

| Desplazamiento | Registro | Acceso | Función |
|---|---|---|---|
| `0x00` | CTRL | R/W | bit 0 ENABLE (barrido continuo), bit 1 START (un barrido) |
| `0x04` | STATUS | R | bit 0 BUSY, bit 1 VALID |
| `0x08` | J1_X | R | Eje X del joystick 1 (10 bits, 0..1023, centro 512) |
| `0x0C` | J1_Y | R | Eje Y del joystick 1 |
| `0x10` | J2_X | R | Eje X del joystick 2 |
| `0x14` | J2_Y | R | Eje Y del joystick 2 |
| `0x18` | BUTTONS | R | bit 0 = J1, bit 1 = J2 (1 = presionado; sincronizados) |
| `0x1C` | CLKDIV | R/W | Divisor del reloj SPI (por defecto 10) |

**Protocolo:** SPI modo 0 (CPOL = 0, CPHA = 0), MSB primero, con el **MCP3008** como esclavo. Cada conversión son 24 pulsos de reloj: byte de inicio, selección de canal (single-ended) y 10 bits de resultado. Reloj SPI = 27 MHz / (2 × 10) = **1,35 MHz**, el máximo del MCP3008 a 3,3 V.

El periférico **no bloquea a la CPU**: una máquina de estados muestrea los cuatro canales en segundo plano y la CPU solo lee los últimos valores guardados.

**Zona muerta:** el motor del grupo 5 usa centro 512 y zona muerta de ±128 (`JOYSTICK_CENTER`, `JOYSTICK_DEADZONE`).

### 4.3 Audio I2S (`0x0047_0000`) — Grupo 3

Registro de un solo número de 32 bits.

**Escritura:**

| Bits | Nombre | Función |
|---|---|---|
| 3:0 | `song_id` | Canción o efecto (0 a 15) |
| 4 | play | 1 = empezar |
| 5 | loop | 1 = repetir sin parar |
| 6 | stop | 1 = detener |

**Lectura:**

| Bit | Nombre | Función |
|---|---|---|
| 0 | `tx_busy` | 1 mientras se transmite una trama I2S |
| 1 | `song_playing` | 1 mientras suena una canción |

**Protocolo de salida:** I2S hacia el **MAX98357A** (amplificador de clase D). Pines: BCLK, LRCK y DIN. Reloj base de muestras 42187,5 Hz.

**Cómo se guardan las melodías:** la ROM de la FPGA se genera desde `soc/pacman_songs.mem`:
- **Tabla de punteros** (palabras `0x00`–`0x0F`): para cada `song_id`, la dirección donde empieza la canción.
- **Notas** (una palabra por nota): bits 31:16 = semiperiodo en muestras (frecuencia = 42187,5 / (2 × semiperiodo); valor 0 = silencio); bits 15:0 = duración en milisegundos.
- **Fin de canción:** `0xFFFF_FFFF`.
- Capacidad: 256 palabras (la dirección de la ROM tiene 8 bits).

**Decisión de implementación:** la ROM se escribe como vector de constantes (`rtl/song_rom_audio.v`), generado desde el `.mem`. Con una memoria inferida, Yosys la mapeaba a BSRAM y nextpnr daba violaciones de hold (-0,16 ns) en la lectura de la dirección. Para resolverlo, la dirección pasa por una compuerta lógica (`rom_addr | {8{rst}}`), que agrega retardo al camino sin cambiar el comportamiento. **Si se cambia `pacman_songs.mem`, hay que regenerar `song_rom_audio.v`.**

**Uso desde el firmware:**
- Menú: lista de melodías `{0, 8, 9, 10}`; cuando una termina (`song_playing` = 0), empieza la siguiente.
- PAC-MAN: canción 2 en bucle. Snake: canción 4 en bucle.
- Efectos del motor: pastilla (1 o 5), muerte o choque (3 o 7), inicio o fin (6). Cada efecto usa la misma voz.

**Limitación:** el periférico tiene **una sola voz**. Un efecto interrumpe la música de fondo; la música no vuelve hasta el siguiente cambio de pantalla.

### 4.4 Framebuffer HUB75 (`0x0048_0000`) — Grupo 4

- **Una palabra de 32 bits por píxel**: `pixel = y × 64 + x`, bits [2:0] = color `{R, G, B}`. El hardware expande ese color al formato del panel.
- Son 4096 palabras (64 × 64).
- `perip_hub75.v` recibe la escritura del bus y la guarda en la memoria del framebuffer; `hub75_panel` lee esa memoria y genera las señales de barrido del panel (fila por fila, con las señales A–E, CLK, LAT y OE).
- El firmware escribe **un cuadro completo** (4096 palabras) por cada paso de la consola (`present()`).

### 4.5 UART (`0x0040_0000`) — Lab 4

Canal de consola con el puente USB de la placa (pines 17 y 18). Sin uso en el firmware actual.

### 4.6 EEPROM I2C (`0x0046_0000`) — Grupo 1, **integrada (solo récords)**

Detalle del flujo, direcciones y pruebas: [explicacion-conexion-consola.md](explicacion-conexion-consola.md), sección 6.

Registros del RTL del Grupo 1 (`grupo1-memoria-externa/integracion/rtl/perip_i2c.v`):

| Desplazamiento | Registro | Función |
|---|---|---|
| `0x00` | CONTROL | bit 0 START, bit 1 STOP, bit 2 WRITE, bit 3 READ, bit 4 NACK |
| `0x04` | TX_DATA | Byte a enviar |
| `0x08` | RX_DATA | Byte recibido |
| `0x0C` | STATUS | bit 0 BUSY, bit 1 ACK_IN (0 = respondió), bit 2 DONE |
| `0x10` | CLK_DIV | Divisor de SCL (escribir 67 a 27 MHz, para unos 100 kHz) |

El firmware usa esta EEPROM solo para guardar los récords (`console.records`): 4 bytes en las direcciones 0x0000 a 0x0003. Ver la sección 6 de [explicacion-conexion-consola.md](explicacion-conexion-consola.md).

**Protocolo:** I2C con drenador abierto y pull-ups de 4,7 kΩ a 3,3 V. Dirección de la EEPROM 24LC256: `0x50`. Pines propuestos: SCL = 31, SDA = 32.

**Estado:** el RTL y el driver de C existen (`i2c_eeprom.h`), pero **no está instanciado en el SoC del grupo 6**. Está pendiente integrarlo, definir el formato de los récords (cinco por juego, con iniciales) y probarlo en la protoboard.

---

## 5. Flujo del firmware

Archivo principal: `soc/firmware/main.c`.

```
arranque
  └─ JOY_CTRL = 1          (barrido continuo del joystick)
  └─ console_init()        (motor del grupo 5)
  └─ bucle infinito:
       1. leer joysticks (J1 y J2: ejes y botones)
       2. dirección de J1 para la brújula
       3. si está el SPLASH:
            - si hay movimiento o botón → salir del splash
            - dibujar splash (unal_menu.c)
       4. si no:
            - make_input(): datos del joystick al motor
              (en RESULTADO, J1 arriba/abajo → envía "ambos botones" → volver al menú)
            - console_step(): avanza la lógica del juego (grupo 5)
            - música según el modo (menú / PAC-MAN / Snake / silencio)
            - menú: lista de melodías
            - efecto según console.sound
            - dibujar: menú y resultado (unal_menu.c), juego (console_render, grupo 5)
       5. present(): escribe 4096 palabras al framebuffer
       6. tick_delay(): retardo de bucle
```

**Temporización:** la consola no tiene timer. El paso de lógica es **un bucle de retardo** (`FRAME_DELAY_LOOPS = 200000`), que es un valor provisional. El paso del motor debería ser de unos 150 ms, pero no está calibrado: hay que medirlo en la placa o en simulación y ajustarlo.

**Responsabilidades:**
- **Grupo 5:** lógica del juego (`console_step`), dibujo de las pantallas de juego (`console_render`), tipos y constantes.
- **Grupo 6:** arranque, lectura de periféricos, traducción de entradas, pantallas de splash, menú y resultado (`unal_menu.c`), música y efectos, y la integración de todo lo anterior.

---

## 6. Pines y ubicación física

El detalle de cada pin, su banco y su estado (confirmado, propuesto o pendiente) está en:

- [00-indice.md](conexion-fpga/00-indice.md): tabla general y pines reservados de la placa.
- [01-pantalla-hub75.md](conexion-fpga/01-pantalla-hub75.md): pantalla, con la reubicación propuesta.
- [02-joystick-mcp3008.md](conexion-fpga/02-joystick-mcp3008.md): joysticks.
- [03-eeprom-i2c.md](conexion-fpga/03-eeprom-i2c.md): EEPROM.
- [04-audio-i2s.md](conexion-fpga/04-audio-i2s.md): audio.
- [05-botones-leds-uart.md](conexion-fpga/05-botones-leds-uart.md): botones, LEDs y UART.

Resumen de `soc/top.cst` vigente: pantalla en 25–30, 33, 34, 35, 40, 41, 42, 51, 53 (el pin 35 corresponde a la fila D, que el panel rotula NC: pendiente de confirmar); joystick en 54–57 (SPI) y 48–49 (SW); audio en 38 (BCLK), 36 (LRCK), 37 (SDIN); EEPROM propuesta en 31–32.

---

## 7. Decisiones de integración y por qué

| Decisión | Motivo |
|---|---|
| Periféricos en el bus por `cs[i]`, con decodificación de 16 bits altos | Es el esquema del Lab 4 y permite agregar periféricos sin cambiar a los demás |
| Joystick desde el periférico del Grupo 2, sin cambios | Se respeta el trabajo del grupo y su mapa de registros |
| Joystick como única entrada de juego (S1/S2 fuera del juego) | Los joysticks ya están conectados a la FPGA; los botones de la placa quedan libres |
| Audio en `0x0047_0000` y no en `0x0044_0000` | Es la dirección que documenta el Grupo 3 |
| Melodías en la ROM de la FPGA, sin memoria externa | La EEPROM es lenta (I2C a 100 kHz) y la flash de la placa es la de configuración; las melodías caben en 256 palabras |
| ROM como vector de constantes con compuerta en la dirección | Evita la BSRAM, que daba violaciones de hold en nextpnr |
| Un solo framebuffer de 4096 palabras, escrito completo por cuadro | Simplicidad; el panel se refresca desde la misma memoria |
| Pantallas de menú y resultado propias (`unal_menu.c`) | El motor del grupo 5 tenía controles de teclado ("ENTER", "ESC") y el resultado no permitía volver al menú con el joystick |
| Pistas del menú originales o de dominio público | Evitar material con derechos de autor |
| Reloj del bucle por retardo, no por timer | El SoC no tiene timer; es una limitación a resolver |

---

## 8. Verificación realizada

| Qué | Resultado |
|---|---|
| Simulación del SoC con firmware (`make sim`) | PASS: 4096 escrituras al framebuffer, 982 píxeles no negros |
| Síntesis y place & route (`make syn`) | OK sin violaciones de hold; 2588 LUT4 de 8640 (30 %); 34 E/S de 276 |
| Frecuencia máxima | ~72 MHz (reloj de 27 MHz) |
| Carga a la Tang Nano 9K (`make config`) | CRC correcto |
| Pantallas del menú y resultado | Revisadas en imagen generada desde el mismo código; pendiente confirmar en el panel real |
| Validador de pines (`validar_pines.py`) | 0 errores; avisos esperados |

**No verificado todavía:**
- Lectura real del joystick en la placa (la simulación no modela el ADC).
- Sonido real del MAX98357A con la ganancia final.
- Pantalla con la reubicación propuesta (solo el pin 35 y la fila D siguen en discusión).
- EEPROM: no instanciada.
- Temporización del juego: pendiente de calibrar.

---

## 8.1 Cómo sigue un dato, de punta a punta

Ejemplo: mover el joystick 1 hacia arriba.

```
Joystick 1 (VRy)
   │  voltaje analógico
   ▼
MCP3008 (CH1)  ──SPI 1,35 MHz──►  perip_joystick (0x0043_0000)
                                    │  guarda el valor en J1_Y (0x0C)
                                    ▼
FemtoRV32  ── lw 0x0043_000C ──►  main.c: read_joysticks()
                                    │  direction_of(): 512 − valor > 128 → UP
                                    ▼
                              make_input() → console_step() (grupo 5)
                                    │  pacman_tick(): Pac-Man intenta moverse arriba
                                    ▼
                              console_render() / unal_draw_menu()
                                    │  escribe 4096 palabras
                                    ▼
                              framebuffer (0x0048_0000) → hub75_panel → panel
```

Cada paso puede probarse por separado. La brújula del menú muestra el paso de `direction_of()` y de la lectura del joystick 1.

## 8.2 Cómo probar en la placa, en orden

Probar un periférico a la vez. Si uno falla, no seguir con el siguiente.

| # | Qué probar | Cómo | Qué debe verse | Si falla |
|---|---|---|---|---|
| 1 | Panel | Cargar el bitstream y mirar el panel | Splash con el logo y "PULSA J1" | Revisar filas (pin 35/fila D), colores y el adaptador de nivel |
| 2 | Joystick 1 | Mover el joystick 1 en el menú | La brújula cambia con la dirección | Revisar `mcp_*` (54–57), alimentación 3,3 V y el `CH` del MCP3008 |
| 3 | Botones J1/J2 | Pulsar cada botón del joystick | Se elige o se confirma en el menú | Revisar `joy_sw_n` (48, 49) |
| 4 | Audio | Entrar al menú | Suena la melodía del menú en bucle | Revisar BCLK 38, LRC 36, DIN 37, GAIN y VIN |
| 5 | Juego | Entrar a PAC-MAN y mover | Pac-Man se mueve y gira en las esquinas | Revisar el tiempo de paso (`FRAME_DELAY_LOOPS`) |
| 6 | Resultado | Perder una partida | Aparece DERROTA con BOTON REPETIR y ARRIBA: MENU | Revisar `make_input()` |
| 7 | EEPROM | (pendiente de integrar) | — | — |

Antes de cada prueba, comprobar con multímetro que no hay cortocircuitos y que las alimentaciones son las correctas.

## 8.3 Dónde está cada cosa en el código

| Qué | Archivo |
|---|---|
| Entrada de joysticks, música, efectos y bucle | `soc/firmware/main.c` |
| Pantallas de splash, menú y resultado | `soc/firmware/unal_menu.c` |
| Lógica de juego y pantallas de juego | `grupo5-juego-menu/firmware/` (no se modifica) |
| Conexión de periféricos al bus | `soc/SOC.v`, `soc/chip_select.v` |
| Pines | `soc/top.cst` |
| Melodías | `soc/pacman_songs.mem` → `rtl/song_rom_audio.v` (regenerar) |
| Joystick, audio y pantalla | `rtl/perip_joystick.v`, `rtl/perip_audio.v`, `rtl/perip_hub75.v` |

## 9. Pendientes, en orden

1. Calibrar el tiempo de paso del juego (`FRAME_DELAY_LOOPS`) y validar la lectura de los joysticks en la placa.
2. Confirmar la fila D del panel con multímetro y decidir la reubicación definitiva de la pantalla.
3. Instanciar la EEPROM en `0x0046_0000` y definir el formato de los récords con el Grupo 1.
4. Afinar el audio con la ganancia del MAX98357A y revisar el nivel de VIN.
5. Evaluar una segunda voz en el audio si se quiere música de fondo bajo los efectos.
