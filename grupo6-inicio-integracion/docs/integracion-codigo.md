# Integración de código: cómo se comunican los módulos (Grupo 6)

Este documento describe la integración **a nivel de código**: qué instancia a qué, con qué señales, cómo se conectan los `.v` entre sí y cómo se conecta el firmware en C con el hardware. Complementa a [integracion-soc.md](integracion-soc.md), que describe la arquitectura y las direcciones.

Todas las rutas son relativas a `grupo6-inicio-integracion/`.

---

## 1. Jerarquía de módulos

```
top                                   soc/top.v          (pines físicos, reset de encendido)
└── SOC                               soc/SOC.v          (bus, periféricos, cableado)
    ├── FemtoRV32  CPU                soc/cores/cpu/femtorv32_quark.v
    ├── chip_select                   soc/chip_select.v  (decodificación y multiplexor de lectura)
    ├── Memory     RAM                soc/cores/memory/Memory.v   (32 KB, carga firmware.hex)
    ├── peripheral_uart               soc/cores/uart/perip_uart.v (Lab 4)
    │   ├── uart_tx / uart_rx         soc/cores/uart/uart.v
    │   └── peripheral_uart_addr_decoder / _register_control
    ├── peripheral_mult  mult1        soc/cores/mult/perip_mult.v (Lab 4)
    │   └── mult                      soc/cores/mult/mult.v
    ├── perip_gpio  gpio              rtl/perip_gpio.v            (LEDs y botones, Lab 4)
    ├── perip_joystick  joy           rtl/perip_joystick.v        (Grupo 2)
    ├── i2s_melody_peripheral  per_audio   rtl/perip_audio.v      (Grupo 3)
    │   ├── song_rom_audio  u_song_rom     rtl/song_rom_audio.v   (melodías, Grupo 6)
    │   └── i2s_tx_core  u_i2s_core        rtl/perip_i2s_core.v   (Grupo 3)
    ├── perip_hub75  hub_bus          rtl/perip_hub75.v           (Grupo 4 -> bus, Grupo 6)
    └── hub75_panel  panel            rtl/hub75/hub75_panel.v     (Grupo 4 -> SoC, Grupo 6)
        ├── hub75_fb       fb         rtl/hub75/hub75_fb.v        (framebuffer 64x64)
        ├── hub75_datapath datapath   rtl/hub75/hub75_datapath.v  (lee el framebuffer y saca el barrido)
        └── hub75_control  controller rtl/hub75/hub75_control.v   (secuencia de tiempos)
```

**Dónde se instancian los periféricos del grupo 6:** todos dentro de `SOC.v`. `top.v` solo instancia `SOC` y genera el reset.

**Qué archivos son del grupo 6 y cuáles se copiaron de otros grupos:**

| Archivo | Origen | Cambios en el grupo 6 |
|---|---|---|
| `rtl/perip_joystick.v` | Grupo 2 (`grupo2-joystick/Codigo/rtl/`) | Ninguno |
| `rtl/perip_audio.v` | Grupo 3 (`Implementacion/soc_Peri_Audio/rtl/`) | Lectura de la ROM por `song_rom_audio` y dirección por compuerta lógica (ver §5.3) |
| `rtl/perip_i2s_core.v` | Grupo 3 | Ninguno (los comentarios aún dicen GPIO 35 y 36/37; el pin real del BCLK es 38) |
| `rtl/song_rom_audio.v` | Grupo 6 | Generado desde `soc/pacman_songs.mem` |
| `rtl/perip_hub75.v`, `rtl/hub75/*.v` | Grupo 4 | Adaptados al bus y a la interfaz del SoC |
| `rtl/perip_gpio.v` | Lab 4 | Ninguno |
| `soc/*` (CPU, RAM, UART, mult, chip_select) | Lab 4 | `chip_select` con `cs[4]` reasignado a `0x0047` |

Los archivos copiados **no se modifican en los grupos de origen**: se trabaja sobre la copia del grupo 6.

---

## 2. Interfaz común de los periféricos

Todos los periféricos MMIO del SoC siguen el mismo contrato:

| Señal | Dirección | Significado |
|---|---|---|
| `clk` | entrada | Reloj de 27 MHz |
| `rst` / `reset` | entrada | Reset **activo en alto** (los periféricos del grupo 2 y 3 lo usan así) |
| `cs` | entrada | Selección del periférico, decodificada por `chip_select` (`cs[i]`) |
| `addr` | entrada | Bits bajos de `mem_addr` (`[4:0]` o `[3:0]`), eligen el registro |
| `wr` | entrada | Escritura: `wr = |mem_wmask` |
| `rd` | entrada | Lectura: `rd = mem_rstrb` |
| `d_in` | entrada | Dato escrito por la CPU (`mem_wdata`) |
| `d_out` | salida | Dato leído hacia la CPU (llega por `chip_select`) |

**Polaridad del reset:** la CPU y `SOC` usan `resetn` **activo en bajo**. Cada periférico recibe `!resetn`. Si se omite la negación, el periférico queda en reset permanente (ver el README del grupo 2).

**Latencia de lectura:** `d_out` se registra, así que el dato aparece un ciclo después de `rd`. El firmware no necesita tratarlo de forma especial porque la CPU espera el dato en el mismo acceso.

**Escrituras:** se hacen con `wr = |mem_wmask`. El framebuffer y la ROM son la excepción: el framebuffer solo acepta escritura (`fb_we = wr & cs_fb`).

---

## 3. Bus y decodificación (`SOC.v` y `chip_select.v`)

`SOC.v` conecta la CPU, la RAM y los periféricos:

```verilog
FemtoRV32 CPU (
    .mem_addr(mem_addr), .mem_rdata(mem_rdata), .mem_rstrb(mem_rstrb),
    .mem_wdata(mem_wdata), .mem_wmask(mem_wmask), ...);

chip_select chip_select (
    .mem_addr(mem_addr),
    .chip0_dout(uart_dout), .chip1_dout(gpio_dout), .chip2_dout(mult_dout),
    .chip3_dout(joy_dout),  .chip4_dout(audio_dout), .chip5_dout(32'b0),
    .chip6_dout(RAM_rdata), .chip7_dout(fb_dout),   .chip8_dout(32'b0),
    .cs(cs), .mem_rdata(mem_rdata));
```

- `chip_select` mira `mem_addr[31:16]`, genera `cs[8:0]` (un bit por periférico) y en lectura hace el **multiplexor**: `mem_rdata` toma el `chipN_dout` que corresponde al `cs` activo.
- Si ninguna dirección coincide, `cs[6]` (la RAM) queda activo.
- Las señales `cs_chip1`, `cs_chip3`, `cs_chip4`, `cs_fb` son simplemente `cs[1]`, `cs[3]`, `cs[4]`, `cs[7]` en `SOC.v`.

`wr` y `rd` se derivan una sola vez en `SOC.v` (`wire wr = |mem_wmask; wire rd = mem_rstrb;`) y se pasan a todos los periféricos. **Orden de declaración:** `wr` y `rd` deben declararse antes de la instancia que los usa; en Verilog estricto, usar una señal antes de declararla da error. Por eso la instancia del joystick y la del audio van después de la sección de la RAM.

---

## 4. Conexiones por periférico

### 4.1 Joystick (`perip_joystick joy`)

| Puerto | Conectado a | Origen / destino |
|---|---|---|
| `clk` | `clk` | reloj del SoC |
| `rst` | `!resetn` | reset (activo en alto) |
| `d_in` | `mem_wdata` | escritura de la CPU |
| `cs` | `cs_chip3` (= `cs[3]`) | decodificación `0x0043_xxxx` |
| `addr` | `mem_addr[4:0]` | registro (`0x00`–`0x1C`) |
| `rd` / `wr` | `rd` / `wr` | acceso |
| `d_out` | `joy_dout` → `chip3_dout` | lectura hacia la CPU |
| `mcp_cs_n`, `mcp_sck`, `mcp_mosi` | salidas de `SOC` → `top` → pines 54, 55, 56 | SPI hacia el MCP3008 |
| `mcp_miso` | entrada de `SOC` ← `top` ← pin 57 | SPI desde el MCP3008 |
| `btn_n` | `joy_sw_n[1:0]` ← pines 48, 49 | pulsadores SW (activos en bajo) |

Dentro del periférico, una máquina de estados (`S_IDLE`, `S_SETUP`, `S_BIT`, `S_END`, `S_GAP`) genera la trama SPI de 24 pulsos y guarda cada eje en `j1x`, `j1y`, `j2x`, `j2y`. Los pulsadores pasan por dos flip-flops de sincronización antes de llegar a `BUTTONS`.

### 4.2 Audio (`i2s_melody_peripheral per_audio`)

| Puerto | Conectado a | Notas |
|---|---|---|
| `clk`, `rst` | `clk`, `!resetn` | |
| `cs` | `cs_chip4` (= `cs[4]`) | dirección `0x0047_xxxx` |
| `wr`, `rd` | `wr`, `rd` | |
| `addr` | `mem_addr[3:0]` | registro único en `0x0047_0000` |
| `d_in` | `mem_wdata` | comando: ID, play, loop, stop |
| `d_out` | `audio_dout` → `chip4_dout` | estado: `tx_busy` (bit 0), `song_playing` (bit 1) |
| `bclk`, `lrck`, `sdin` | `audio_bclk`, `audio_lrck`, `audio_sdin` → `top` → pines 38, 36, 37 | I2S hacia el MAX98357A |

Por dentro, `i2s_melody_peripheral` contiene:
- **Secuenciador** (`SEQ_IDLE`, `SEQ_FETCH_PTR`, `SEQ_WAIT_PTR`, `SEQ_FETCH_NOTE`, `SEQ_WAIT_NOTE`, `SEQ_PLAY_NOTE`): lee la tabla de punteros, después las notas, y las convierte en semiperiodos y duraciones.
- **Generador de onda cuadrada:** `pcm_sample` vale `AMP_POS` o `AMP_NEG` según el semiperiodo, o 0 en silencio.
- **`i2s_tx_core u_i2s_core`:** recibe `tx_start` y `pcm_sample` (muestra de 16 bits) y devuelve `tx_busy` y `tx_done`. Genera `bclk`, `lrck` y `sdin`.

### 4.3 ROM de melodías (`song_rom_audio u_song_rom`)

| Puerto | Conectado a |
|---|---|
| `addr[7:0]` | `rom_addr_d = rom_addr \| {8{rst}}` |
| `data[31:0]` | `song_rom_word` → `rom_data` (registro) |

La ROM es un **vector de constantes** (`rom = {32'h..., ..., 32'h...}`) y la lectura es `rom[addr*32 +: 32]`. Con la compuerta de dirección, la síntesis termina sin violaciones de hold. El reporte no indica si Yosys la dejó en lógica o en BSRAM; hay que revisarlo en el log de síntesis si cambia el resultado.

**La compuerta `| {8{rst}}`:** `rst` vale 0 en operación normal, así que la dirección no cambia. Su función es agregar retardo entre el registro `rom_addr` y la lógica de la ROM, para evitar violaciones de hold que aparecían cuando la ROM se inferia como BSRAM.

### 4.4 Panel HUB75 (`perip_hub75 hub_bus` y `hub75_panel panel`)

Son dos bloques distintos:

**`perip_hub75` (puerto del bus):**

| Puerto | Conectado a |
|---|---|
| `cs_fb` | `cs_fb` (= `cs[7]`, `0x0048_xxxx`) |
| `wr`, `rd`, `d_in`, `addr` | bus (`addr` completo, usa `addr[13:2]` como índice de píxel) |
| `d_out` | `fb_dout` → `chip7_dout` (siempre 0; el framebuffer no se lee) |
| `fb_we` | `wr & cs_fb` |
| `fb_wa` | `addr[13:2]` (índice de píxel 0..4095) |
| `fb_wd` | `d_in[2:0]` (color `{R,G,B}`) |

**`hub75_panel` (controlador del panel):** recibe `fb_we`, `fb_wa`, `fb_wd` y genera las salidas del conector:

| Interno | Función |
|---|---|
| `hub75_fb fb` | Memoria del framebuffer. Escritura por `we/wa/wd`. Lectura por `addr_top` y `addr_bot` (dos mitades: filas 0–31 y 32–63), devuelve `pix_top` y `pix_bot`. |
| `hub75_datapath datapath` | Contadores de columna, fila, plano de color y temporización. Toma los píxeles del framebuffer y saca `r1..b2` y `addr` (fila). |
| `hub75_control controller` | Máquina de estados que secuencia `load_rgb`, `inc_col`, `inc_row`, `inc_plane`, etc., y genera `hub_clk`, `hub_lat`, `hub_oe`. |

El framebuffer tiene una sola escritura (desde la CPU) y lecturas continuas (desde el barrido): el panel se refresca mientras la CPU escribe el siguiente cuadro. La CPU escribe 4096 palabras por cuadro (`present()` en `main.c`).

### 4.5 GPIO, UART y multiplicador (Lab 4)

- `perip_gpio gpio`: parámetros `N_LEDS = 6` y `N_BOT = 2`. Recibe `botones` desde `top` (ya invertidos con `~btn`) y entrega `LEDS` hacia `top` (que los invierte para los LEDs activos en bajo).
- `peripheral_uart per_uart`: parámetros `clk_freq = 27000000` y `baud = 57600`. Conecta `TXD` y `RXD` a los pines 17 y 18.
- `peripheral_mult mult1`: multiplicador del Lab 4, sin uso en el firmware.

---

## 5. Nivel superior (`top.v`)

`top` hace tres cosas:

1. **Reset de encendido:** `rst_cnt` cuenta hasta 2^16 y `resetn = &rst_cnt`. Mientras `resetn` es 0, todo el SoC está en reset.
2. **Inversión de entradas y salidas de la placa:** `SOC.botones = ~btn` (los botones son activos en bajo) y `led = ~leds_pos`.
3. **Conexión de los pines:** los puertos del `top` son los que nombra `top.cst`. El validador (`validar_pines.py`) comprueba que cada `IO_LOC` tenga su puerto y que no sobre ninguno.

Los puertos del `top` son:

| Grupo | Puertos |
|---|---|
| Reloj y botones | `clk`, `btn[1:0]` |
| LEDs y UART | `led[5:0]`, `uart_tx`, `uart_rx` |
| Pantalla | `hub_r1, hub_g1, hub_b1, hub_r2, hub_g2, hub_b2`, `hub_addr[4:0]`, `hub_clk`, `hub_lat`, `hub_oe` |
| Joystick | `mcp_cs_n`, `mcp_sck`, `mcp_mosi`, `mcp_miso`, `joy_sw_n[1:0]` |
| Audio | `audio_bclk`, `audio_lrck`, `audio_sdin` |

---

## 6. Del código C al hardware

### 6.1 Archivos del firmware

| Archivo | Función |
|---|---|
| `soc/firmware/crt0.S` | Arranque: pila y salto a `main` |
| `soc/firmware/linker.ld` | Ubica todas las secciones en la RAM (origen `0x0000_0000`, 32 KB) |
| `soc/firmware/main.c` | Bucle principal, entradas, música y efectos, `present()` |
| `soc/firmware/unal_menu.c` / `.h` | Pantallas de splash, menú y resultado |
| `soc/firmware/minilib.c` | Funciones de C mínimas (sin biblioteca estándar) |
| `grupo5-juego-menu/firmware/*.c` | Motor del juego (`console_step`, `console_render`, PAC-MAN, Snake); se compila directamente, no se copia |

### 6.2 Cómo el C habla con el hardware

Los periféricos son **direcciones de memoria**. El firmware las declara como punteros `volatile`:

```c
#define JOY_CTRL   (*(volatile uint32_t *)(0x00430000u + 0x00u))
#define AUDIO_REG  (*(volatile uint32_t *)0x00470000u)
#define HUB75_FB   ((volatile uint32_t *)0x00480000u)
```

- `volatile` impide que el compilador omita o reordene los accesos.
- Leer `JOY_J1_X` hace un `lw` a `0x0043_0008`, y escribir `AUDIO_REG` hace un `sw` a `0x0047_0000`.
- No hay drivers ni llamadas al sistema: el acceso es directo.

### 6.3 Del motor del grupo 5 al hardware

El motor del grupo 5 es independiente del hardware. La integración le pasa datos y recibe resultados:

| Dirección | Qué se pasa | Dónde |
|---|---|---|
| Entrada | `JoystickInput` (ejes de 10 bits y botones) | `make_input()` en `main.c` |
| Salida lógica | `console.sound` (efecto del paso) | `play_event()` → comando de audio |
| Salida lógica | `console.mode`, `console.result` | `music_for_mode()`, `unal_draw_result()` |
| Salida visual | Framebuffer lógico `uint8_t frame[4096]` | `console_render()` o `unal_draw_*()` |
| Presentación | `frame` → 4096 palabras en `0x0048_0000` | `present()` |

**Responsabilidad:** el motor no sabe nada de direcciones de memoria. `main.c` es el único archivo que conoce los registros.

### 6.4 Compilación y carga

```
firmware/main.c + motor del grupo 5 + unal_menu.c
    │  build_firmware.sh (riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -Os)
    ▼
build/firmware.elf → build/firmware.bin (truncado a 32 KB)
    │  od → 8192 palabras de 32 bits, una por línea
    ▼
firmware.hex  ──► Memory.v ($readmemh) ──► RAM del SoC
                                              │
Verilog (top, SOC, periféricos, song_rom_audio) + top.cst
    │  yosys synth_gowin → nextpnr-himbaechel → gowin_pack
    ▼
build/top.fs  ──► openFPGALoader (make config) ──► Tang Nano 9K
```

**Dependencias del Makefile:** `build/top.fs` depende de `firmware.hex` y de todos los `.v`. Si cambia `firmware.hex` (el C) o cambia un `.v`, la síntesis se rehace.

**Simulación:** `make sim` aplana el SoC en `build/SOC_flat.v` con Yosys (Icarus no acepta algunas referencias hacia adelante) y corre `sim/SOC_tb_juego.v`. El testbench cuenta las escrituras al framebuffer y comprueba que hay píxeles encendidos (PASS).

---

## 7. Inconsistencias conocidas (para limpiar)

| Dónde | Qué dice | Qué es cierto |
|---|---|---|
| `rtl/perip_i2s_core.v` (comentarios) | BCLK en GPIO 35, LRCK en 36, SDIN en 37 | BCLK en **38** (el 35 es la fila D del panel) |
| `rtl/perip_audio.v` (comentarios) | "ROM externa ($readmemh)" | La ROM es `song_rom_audio`, generada como vector |
| `rtl/perip_audio.v` (parámetro `MEM_FILE`) | Carga el `.mem` con `$readmemh` | El parámetro ya no se usa; la fuente es `song_rom_audio.v` |
| `top.cst` (cabecera) | Comentarios de otros grupos | Revisar al consolidar |
| `soc/build/SOC_flat.v` | Archivo generado | No editar; se regenera con `make sim` |
| `chip_select.v` (comentarios) | `cs[4]` "libre" en algunos lugares | `cs[4]` es el audio (`0x0047`) |

---

## 8. Cómo regenerar lo que depende de otra cosa

| Si cambia | Hay que hacer |
|---|---|
| `soc/firmware/*.c` | `make firmware` (regenera `firmware.hex`), luego `make syn` y `make config` |
| `soc/pacman_songs.mem` | Regenerar `rtl/song_rom_audio.v` con el script de generación (pendiente de guardar en el repo; hoy se hizo con un script temporal), luego `make syn` |
| `soc/top.cst` | `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`, luego `make syn` |
| Un `.v` del SoC | `make sim` para comprobar, luego `make syn` y `make config` |
| Grupo 5 (motor) | `make firmware`; no modificar el motor, pedir cambios al grupo 5 |
