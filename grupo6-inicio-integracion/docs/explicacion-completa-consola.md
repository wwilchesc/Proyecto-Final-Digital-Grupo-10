# Explicación completa de la consola: cómo se comunica todo

Este documento explica **cómo funciona y cómo lo armamos**: los bits que viajan por cada cable, cómo se crean y suenan las melodías, cómo se pintan los píxeles en el panel, cómo los joysticks mueven los objetos del juego y cómo se unió todo en un solo programa. Es más detallado que [explicacion-conexion-consola.md](explicacion-conexion-consola.md), que queda como resumen.

Los diagramas están en **Mermaid**, que GitHub, VS Code (extensión) y <https://mermaid.live> renderizan sin instalar nada.

---

## 0. Glosario mínimo

| Término | Qué significa en este proyecto |
|---|---|
| **FPGA** | Chip reconfigurable. Aquí la Tang Nano 9K (Gowin GW1NR-9). Todo el hardware se describe en Verilog y se "graba" como un bitstream (`top.fs`). |
| **SoC** | "Sistema en un chip": procesador + memoria + periféricos, todo dentro de la FPGA. |
| **FemtoRV32** | Procesador RISC-V pequeño (RV32I). Ejecuta el programa en C que compilamos. |
| **Bus** | Conjunto de cables que el procesador usa para leer y escribir: dirección (32 bits), dato de escritura, máscara de bytes y señal de lectura. |
| **MMIO** (*memory-mapped I/O*) | Entrada/salida por direcciones: escribir en `0x0048_0000` no guarda un dato en la RAM sino que cambia algo en un periférico. |
| **`cs[i]`** (*chip select*) | Señal de una línea que dice "esta dirección es mía". La genera el decodificador. |
| **Registro** | Posición de un periférico que se lee o escribe por una dirección (`base + desplazamiento`). |
| **SPI** | Protocolo de 4 cables (SCK, MOSI, MISO, CS) para hablar con un chip; el maestro da el reloj. |
| **I2C** | Protocolo de 2 cables (SCL, SDA) de drenador abierto, con dirección de dispositivo. |
| **I2S** | Protocolo de audio digital de 3 cables (BCLK, LRCK, DIN). |
| **Framebuffer** | Memoria con un valor por píxel; el panel lee de aquí. |
| **BCM** (*bit-plane*) | Técnica de paneles LED en la que cada bit de color se muestra en un "plano" con un tiempo distinto. |
| **FSM** | Máquina de estados finitos: el "cerebro" de un periférico que decide qué hace en cada ciclo. |
| **Frame / cuadro** | Una imagen completa del juego (64×64). El firmware dibuja un cuadro por vuelta de su bucle. |

---

## 1. Mapa general: qué habla con qué

```mermaid
flowchart LR
    subgraph PC[Tu PC]
        USB[Puerto USB / UART]
    end
    subgraph FPGA[FPGA Tang Nano 9K · un reloj de 27 MHz]
        CPU[FemtoRV32<br/>programa en C]
        BUS{{Bus de 32 bits<br/>mem_addr · mem_wdata · mem_wmask · mem_rstrb}}
        DEC[chip_select<br/>decodifica mem_addr 31:16]
        RAM[(RAM 32 KB<br/>0x0000_0000<br/>código, datos, pila)]
        GPIO[GPIO<br/>0x0041_0000]
        UART[UART<br/>0x0040_0000]
        MULT[Multiplicador<br/>0x0042_0000]
        JOY[Joystick SPI<br/>0x0043_0000]
        EE[EEPROM I2C<br/>0x0046_0000]
        AUD[Audio I2S<br/>0x0047_0000]
        FB[Framebuffer<br/>0x0048_0000]
        PANEL[Barrido HUB75<br/>hub75_panel]
    end
    CPU <--> BUS
    BUS <--> DEC
    DEC --> RAM
    DEC --> GPIO
    DEC --> UART
    DEC --> MULT
    DEC --> JOY
    DEC --> EE
    DEC --> AUD
    DEC --> FB
    FB --> PANEL
    UART <--> USB
    GPIO --> LEDS[LEDs y botones S1/S2]
    JOY <-- SPI --> ADC[MCP3008 ADC<br/>+ 2 joysticks KY-023]
    EE <-- I2C --> E2P[24LC256 EEPROM<br/>récords]
    AUD -- I2S --> AMP[MAX98357A<br/>parlante]
    PANEL -- HUB75 --> LED[Panel LED 64×64]
```

**Idea central:** el programa en C no sabe nada de SPI, I2C, I2S ni de paneles. Solo escribe y lee números en direcciones. Cada periférico es un bloque de hardware que **escucha en su dirección** y convierte esos números en las señales de su protocolo.

---

## 2. Reloj: un oscilador, muchos contadores

### 2.1 De dónde sale el reloj

Hay **un solo oscilador de 27 MHz** (pin 52). No usamos PLL. Todo el sistema es síncrono: el procesador y cada periférico cambian sus señales en el mismo flanco de ese reloj. Para velocidades más lentas, cada periférico **cuenta flancos** y cambia su señal cada cierto número de cuentas.

```mermaid
flowchart TB
    OSC[Oscilador 27 MHz<br/>pin 52] --> CPU[Procesador y bus<br/>27 MHz]
    OSC --> RST[Reset de encendido<br/>contador de 16 bits<br/>2^16 ciclos ≈ 2,4 ms]
    OSC --> U[UART<br/>÷ 27e6 / 57600 / 16 = 29]
    OSC --> I[I2C EEPROM<br/>SCL = 27e6 / 4·68 ≈ 99,3 kHz]
    OSC --> J[SPI joystick<br/>SCK = 27e6 / 2·10 = 1,35 MHz]
    OSC --> A[I2S audio<br/>BCLK = 27e6 / 20 = 1,35 MHz<br/>LRCK = BCLK / 32 = 42,1875 kHz]
    OSC --> H[Panel HUB75<br/>planos BCM: 8·2^p ciclos]
    OSC --> F[Juego<br/>bucle por software<br/>FRAME_DELAY_LOOPS · sin reloj real]
```

### 2.2 Tabla de divisores

| Periférico | Fórmula | Valor con 27 MHz | Por qué ese valor |
|---|---|---|---|
| Procesador y bus | — | 27 MHz | Es el reloj del sistema |
| Reset | 2^16 ciclos | ≈ 2,4 ms | Espera a que todo se estabilice |
| UART | `27e6 / 57600 / 16` | divisor 29 → ≈ 58 190 baudios | Divisor entero: error de ≈1 % |
| I2C EEPROM | `f / (4·(CLK_DIV+1))` | `CLK_DIV = 67` → 99,3 kHz | El estándar es 100 kHz; el reset del grupo 1 (124) estaba calculado para 50 MHz |
| SPI joystick | `f / (2·CLKDIV)` | `CLKDIV = 10` → 1,35 MHz | El MCP3008 a 3,3 V admite hasta 1,35 MHz |
| I2S BCLK | `f / 20` | 1,35 MHz | Da una frecuencia de muestreo de 42,1875 kHz |
| I2S LRCK | `BCLK / 32` | 42,1875 kHz | 32 bits de reloj por trama (16 bits por canal) |
| Panel: plano p | `8 · 2^p` ciclos | 8, 16, 32… 1024 ciclos | Cada bit de color dura el doble que el anterior |
| Juego | bucle vacío | no medible | **Punto débil:** depende del compilador y de `FRAME_DELAY_LOOPS = 200000` (provisional) |

### 2.3 Cómo se "reparte" el reloj en la práctica

Un contador típico de medio periodo (joystick) funciona así:

```text
clk:      _|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_ ...
tick:     0 1 2 3 4 5 6 7 8 9 | 0 1 2 3 4 5 6 7 8 9 | ...
                              ↑ tick_done (tick == CLKDIV-1)
SCK:      ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾____________________ (cambia cada tick_done)
```

Cada `tick_done` invierte SCK. Dos medios periodos = un periodo de SCK = 20 ciclos de 27 MHz.

---

## 3. El bus y la decodificación de direcciones

### 3.1 Qué viaja en cada escritura o lectura

Cuando el programa escribe `*(uint32_t*)0x00460008 = x`, el procesador pone estas señales en el bus:

| Señal | Ancho | Ejemplo | Significado |
|---|---|---|---|
| `mem_addr` | 32 bits | `0x0046_0008` | Dirección |
| `mem_wdata` | 32 bits | `0x00000034` | Dato a escribir |
| `mem_wmask` | 4 bits | `1111` | Qué bytes escribir (`1111` = palabra completa) |
| `mem_rstrb` | 1 bit | `0` | `1` = es una lectura |

### 3.2 Cómo se decide quién responde

`chip_select.v` mira **solo los 16 bits altos** de la dirección:

```text
mem_addr = 0x0046_0008
           ├── 16 altos = 0x0046  → cs[5] = 1 (EEPROM I2C)
           └── 16 bajos = 0x0008  → registro RX_DATA dentro del periférico (addr[4:0] = 01000)
```

```mermaid
sequenceDiagram
    participant C as FemtoRV32
    participant D as chip_select
    participant E as perip_i2c (EEPROM)
    participant R as RAM
    C->>D: mem_addr = 0x0046_0008, rstrb = 1
    D->>D: mem_addr[31:16] = 0x0046 → cs[5] = 1
    D->>E: cs = 1, addr[4:0] = 0x08
    E-->>D: d_out = RX_DATA (1 ciclo después)
    D-->>C: mem_rdata = d_out (mux por cs)
    Note over R: cs[6] = 0 → la RAM no responde
    C->>D: mem_addr = 0x0000_0100 (programa)
    D->>R: cs[6] = 1 (dirección no asignada cae en la RAM)
```

### 3.3 Mapa de memoria completo

| `cs` | Dirección base | Periférico | Archivo RTL | Grupo | Estado |
|---|---|---|---|---|---|
| `cs[6]` | `0x0000_0000` | RAM 32 KB (código, datos, pila) | `soc/cores/memory/Memory.v` | 6 | Activo |
| `cs[0]` | `0x0040_0000` | UART | `soc/cores/uart/perip_uart.v` | 6 (Lab 4) | Presente, sin uso en el juego |
| `cs[1]` | `0x0041_0000` | GPIO: LEDs y botones S1/S2 | `rtl/perip_gpio.v` | 6 (Lab 4) | Activo (LEDs) |
| `cs[2]` | `0x0042_0000` | Multiplicador | `soc/cores/mult/perip_mult.v` | 6 (Lab 4) | Presente, sin uso |
| `cs[3]` | `0x0043_0000` | Joystick (MCP3008) | `rtl/perip_joystick.v` | 2 | Activo |
| `cs[5]` | `0x0046_0000` | EEPROM I2C 24LC256 | `grupo1…/rtl/perip_i2c.v` | 1 | Integrado (solo récords) |
| `cs[4]` | `0x0047_0000` | Audio I2S | `rtl/perip_audio.v`, `perip_i2s_core.v` | 3 | Activo |
| `cs[7]` | `0x0048_0000` | Framebuffer del panel | `rtl/perip_hub75.v`, `rtl/hub75/*.v` | 4 | Activo |
| `cs[8]` | `0x004C_0000` | Control del panel | — | 4 | Reservado |

Los bloques son de 64 KB porque el decodificador usa 16 bits. Dentro de cada bloque, el periférico usa los bits bajos como registro.

### 3.4 Un detalle que nos costó: la dirección no asignada

Si una dirección no tiene `cs`, cae en la RAM **sin ningún error**. Por eso, antes de cualquier otra prueba, verificamos que `cs[5]` estuviera asignado a `0x0046`. Si no, el programa creía que hablaba con la EEPROM pero leía la RAM.

---

## 4. Joystick: de la palanca al movimiento en pantalla

Esta es la cadena más larga. Va de **voltaje en la palanca → bits en SPI → registro → número en C → dirección → cambio de posición de la serpiente o de PAC-MAN**.

### 4.1 Cadena completa

```mermaid
flowchart LR
    P[Palanca KY-023<br/>voltaje 0 a 3,3 V] --> ADC[MCP3008<br/>convierte a 10 bits]
    ADC -- MISO bits --> SPI[perip_joystick<br/>FSM SPI]
    SPI --> REG[Registros<br/>J1_X J1_Y J2_X J2_Y]
    REG -- lectura MMIO 0x0043_0008.. --> MAIN[main.c<br/>read_joysticks]
    MAIN --> IN[JoystickInput<br/>x, y de 10 bits]
    IN --> DIR[joystick_direction<br/>zona muerta 128 alrededor de 512]
    DIR --> STEP[console_step → snake_tick / pacman_tick]
    STEP --> POS[Cabeza o PAC-MAN<br/>avanza 1 celda]
    POS --> DRAW[console_render<br/>pinta en 64×64]
    DRAW --> FB[present: copia a 0x0048_0000]
```

### 4.2 Los bits del MCP3008, uno por uno

El MCP3008 es un ADC de 8 canales de 10 bits. Para leer un canal, el maestro (la FPGA) manda una **trama de 24 bits** por MOSI y recibe la conversión por MISO al mismo tiempo.

Para el canal **CH0 (J1_X)**, `perip_joystick.v` arma esta palabra de 24 bits:

```text
tx_w = {8'h01, 1'b1, 1'b0, ch[1:0], 4'b0000, 8'h00}
```

| Bit (MSB primero) | Valor (CH0) | Nombre en la hoja de datos | Función |
|---|---|---|---|
| 23 … 16 | `0000 0001` | Start | Bit de inicio = 1 (los ceros antes son relleno) |
| 15 | `1` | SGL/DIFF | Lectura de un solo extremo |
| 14 | `0` | D2 | Selección de canal (bit 2) |
| 13 | `0` | D1 | Selección de canal (bit 1) |
| 12 | `0` | D0 | Selección de canal (bit 0) |
| 11 … 8 | `0000` | (sin uso) | Tiempo de muestreo |
| 7 … 0 | `0000 0000` | (salida) | Durante estos 8 pulsos el ADC envía la conversión por MISO |

Para CH1, CH2 y CH3 solo cambian D1 y D0: `ch = 01, 10, 11`.

**Lo que sale por MISO:** durante los últimos 10 de los 24 pulsos llegan `B9…B0`, el valor de 10 bits. `perip_joystick.v` hace `rx <= {rx[22:0], mcp_miso}` en cada subida de SCK, y al final `j1x <= rx[9:0]`.

### 4.3 Un barrido de 4 canales en el tiempo

```mermaid
sequenceDiagram
    participant F as FSM perip_joystick
    participant A as MCP3008
    loop por cada canal ch = 0..3
        F->>A: CS = 0 (baja)
        Note over F: S_SETUP: espera 1 medio periodo (≥100 ns)
        loop 24 pulsos de SCK (1,35 MHz)
            F->>A: MOSI = bit de tx_w (en la bajada de SCK)
            A-->>F: MISO = bit de la conversión (en la subida de SCK)
        end
        F->>A: CS = 1 (sube)
        Note over F: S_GAP: pausa de seguridad (t_CSH)
        F->>F: guarda rx[9:0] en j1x / j1y / j2x / j2y
    end
    F->>F: valid = 1
```

**Tiempo de un barrido completo:** cada canal ocupa unos 510 ciclos (10 de preparación + 24 bits × 20 ciclos + 20 de cierre). Cuatro canales son unos **2 040 ciclos ≈ 75 µs**. La CPU lee el último valor guardado en cualquier momento, sin esperar: el periférico trabaja en segundo plano.

### 4.4 Registros que ve el programa

| Dirección | Registro | Contenido |
|---|---|---|
| `0x0043_0000` | CTRL | bit 0 = ENABLE (barrido continuo) |
| `0x0043_0004` | STATUS | bit 0 BUSY, bit 1 VALID |
| `0x0043_0008` | J1_X | eje X joystick 1 (10 bits) |
| `0x0043_000C` | J1_Y | eje Y joystick 1 |
| `0x0043_0010` | J2_X | eje X joystick 2 |
| `0x0043_0014` | J2_Y | eje Y joystick 2 |
| `0x0043_0018` | BOTONES | bit 0 = botón J1, bit 1 = botón J2 (ya invertidos, 1 = presionado) |
| `0x0043_001C` | CLKDIV | divisor de SCK (reset 10) |

Los pulsadores pasan por dos flip-flops en serie (`btn_ff1`, `btn_ff2`) para evitar metaestabilidad, y se invierten porque en la placa están activos en bajo.

### 4.5 Del número al "hacia dónde": la zona muerta

En `main.c`, cada eje llega como número de 0 a 1023. El centro es **512** y la zona muerta es **±128** (`JOYSTICK_CENTER`, `JOYSTICK_DEADZONE` en `console.h`).

```text
dx = x − 512        dy = y − 512
si |dx| ≤ 128 y |dy| ≤ 128  →  sin dirección (palanca en el centro)
si |dx| > |dy|              →  LEFT si dx < 0,  RIGHT si dx > 0
si no                       →  UP si dy < 0,    DOWN si dy > 0
```

Es decir: **la dirección dominante** gana. Un empuje diagonal se interpreta como el eje más fuerte.

Para el menú también se usa un **flanco**: `make_input()` solo manda "arriba/abajo" cuando la dirección cambia de neutra a una dirección, para no repetir el movimiento en cada cuadro.

### 4.6 Cómo se mueve una serpiente, paso a paso

Cada vez que el bucle llama a `console_step()`, el motor hace **un paso**. Para la serpiente (`snake.c`):

```mermaid
flowchart TB
    A[Inicio del paso] --> B[Leer dirección de cada jugador<br/>joystick_direction]
    B --> C{¿Es la opuesta a la actual?}
    C -- sí --> D[Ignorar: no puede dar vuelta sobre sí misma]
    C -- no --> E[Cambiar dirección]
    D --> F
    E --> F[Calcular la celda siguiente de la cabeza]
    F --> G{¿La celda siguiente es la manzana?}
    G -- sí --> H[grows = 1: la serpiente crece y suma 1 punto]
    G -- no --> I[grows = 0]
    H --> J{¿Choca con pared o con cuerpo?}
    I --> J
    J -- sí --> K[set_result: pantalla de resultado]
    J -- no --> L[Desplazar el cuerpo: cada celda toma la anterior]
    L --> M[Nueva cabeza en la celda siguiente]
    M --> N{¿Comió?}
    N -- sí --> O[place_apple: nueva manzana en celda libre]
    N -- no --> P[Fin del paso]
    O --> P
```

En **PAC-MAN** (`maze.c`) la lógica es parecida, con dos diferencias: la dirección se guarda y PAC-MAN intenta moverse cada paso (si la pared lo impide, se queda quieto), y los fantasmas solo se mueven en los pasos pares (`ticks % 2 == 0`) para que sean más lentos.

### 4.7 Por qué "parece" que se mueve suave

El juego no tiene reloj de tiempo real. Cada paso ocurre una vez por vuelta del bucle principal (`main.c`), y la vuelta dura lo que tarde `tick_delay()`. **La velocidad del juego es la velocidad del bucle.** Por eso `FRAME_DELAY_LOOPS` se tiene que calibrar en la placa: si el bucle es muy rápido, la serpiente va muy rápido; si es lento, va lenta.

---

## 5. Pintar la pantalla: del objeto al píxel

### 5.1 Dos memorias de imagen

Hay dos "imágenes" distintas y conviene no confundirlas:

| Memoria | Dónde | Formato | Quién la escribe | Quién la lee |
|---|---|---|---|---|
| `frame[64·64]` | RAM del procesador | 1 byte por píxel (color 0–7) | Funciones de dibujo en C (`draw.c`, `unal_menu.c`) | `present()` |
| Framebuffer | Bloques de memoria de la FPGA, en `0x0048_0000` | 1 palabra por píxel (3 bits útiles) | `perip_hub75` (por el bus) | `hub75_panel` (en el barrido) |

El procesador dibuja primero en su RAM (rápido y cómodo) y, al final del cuadro, `present()` copia los 4096 píxeles al framebuffer del hardware.

### 5.2 Cómo se calcula la dirección de un píxel

El píxel `(x, y)` está en la posición `y · 64 + x` del framebuffer. En el hardware, la dirección de bus se convierte en índice con `addr[13:2]`: cada palabra ocupa 4 bytes, así que los bits 13:2 cuentan palabras de 0 a 4095.

```text
pixel (x=5, y=2)  →  índice = 2·64 + 5 = 133
                  →  dirección de bus = 0x0048_0000 + 133·4 = 0x0048_0214
```

### 5.3 Qué guarda cada píxel

El color son **3 bits**: `{R, G, B}`. Cada bit enciende o apaga un canal del LED (con la lógica de `hub75_fb.v`: bit = 1 → `0xFF`, bit = 0 → `0x00`).

| Color (3 bits) | Valor `{R,G,B}` | Color visto |
|---|---|---|
| `000` | 0 | negro |
| `001` | 1 | azul |
| `010` | 2 | verde |
| `011` | 3 | cian |
| `100` | 4 | rojo |
| `101` | 5 | magenta |
| `110` | 6 | amarillo |
| `111` | 7 | blanco |

Son **8 colores fijos**. Como cada canal solo puede estar encendido o apagado, no hay grises intermedios: los planos BCM siempre muestran lo mismo para un píxel encendido.

### 5.4 Cómo el panel "pinta" sin que el procesador intervenga

El panel de 64×64 se recorre en **32 filas**, mostrando dos filas a la vez (una arriba y una abajo, por eso hay R1/G1/B1 y R2/G2/B2).

```mermaid
flowchart TB
    FB[(Framebuffer<br/>4096 palabras)] -->|lee col, fila| RD[Lectura síncrona<br/>rd_top: fila r<br/>rd_bot: fila r+32]
    RD --> EXP[Expansión a 24 bits<br/>bit=1 → FF, bit=0 → 00]
    EXP --> PLN[Selección de plano p<br/>bit p de cada canal]
    PLN --> SH[Desplazamiento de 64 columnas<br/>hub_clk + r1 g1 b1 r2 g2 b2]
    SH --> LAT[hub_lat: guarda la fila]
    LAT --> OE[hub_oe: enciende la fila<br/>durante T = 8·2^p ciclos]
    OE -->|siguiente plano y fila| RD
```

**Paso a paso de la visualización:**

1. Se selecciona la fila `row` (señales A–E, 5 bits = 32 filas).
2. Se leen los 64 píxeles de esa fila (arriba y abajo) y se desplazan uno a uno con `hub_clk`. Cada desplazamiento saca 6 bits de color (r1, g1, b1, r2, g2, b2).
3. `hub_lat` copia lo desplazado a los registros de salida del panel.
4. `hub_oe` enciende los LEDs de esa fila durante `T = 8·2^plano` ciclos.
5. Se repite para los 8 planos (el bit 0 dura 8 ciclos, el bit 7 dura 1024) y luego para la siguiente fila.

El **procesador no participa** en este barrido. Solo cambia el framebuffer; el hardware lo recorre todo el tiempo, por eso no hay parpadeo visible si el juego escribe entre cuadros.

### 5.5 Cómo se dibuja un objeto

Las funciones de `draw.c` trabajan con primitivas simples sobre el arreglo `frame`:

| Función | Qué hace | Ejemplo en el juego |
|---|---|---|
| `dot(x, y, color)` | Un píxel (con recorte en los bordes) | Puntos de PAC-MAN |
| `rect(x, y, w, h, color)` | Rectángulo relleno | Paredes y celdas del laberinto |
| `glyph(c, rows)` | Letra en una matriz de 3×5 bits | Textos: `PUNTOS`, `RECORD` |

**Escala de celdas:**

- Laberinto: 16 × 14 celdas, cada una de **4 × 4 píxeles** (`x = celda.x · 4`).
- Serpiente: 32 × 28 celdas, cada una de **2 × 2 píxeles** (`x = celda.x · 2`).

Así, cada vez que la lógica cambia una celda, el dibujo solo cambia 4 o 2 píxeles por lado. La lógica del juego no sabe nada de píxeles; solo guarda celdas.

**Ejemplo de letra:** la `A` está definida como `010 101 111 101 101` (cada fila de 3 bits es una línea de 3 píxeles). Un bit en 1 enciende el píxel.

```text
A = 010   .#.
    101   #.#
    111   ###
    101   #.#
    101   #.#
```

### 5.6 Del cuadro al panel: `present()`

```c
for (i = 0; i < 64*64; ++i)
    HUB75_FB[i] = frame[i] & 0x7;   // escribe 4096 palabras por el bus
```

Son 4096 escrituras de 32 bits. El hardware de `perip_hub75` las recibe por `cs[7]`, calcula `fb_wa = addr[13:2]` y guarda `fb_wd = wd[2:0]` en la memoria.

---

## 6. Melodías: cómo se crean y cómo suenan

### 6.1 Qué es una nota

Cada nota es una palabra de 32 bits en `pacman_songs.mem`:

```text
 31              16 15               0
 ┌─────────────────┬──────────────────┐
 │ semiperiodo     │ duración en ms   │
 │ (en muestras)   │                  │
 └─────────────────┴──────────────────┘
```

- **Semiperiodo** (bits 31–16): cuántas muestras dura media onda. El valor `0` es silencio.
- **Duración** (bits 15–0): en milisegundos. Se convierte a muestras multiplicando por 42.
- `0xFFFF_FFFF` marca el fin de la melodía.

**Frecuencia:** `f = 42 187,5 / (2 · semiperiodo)`.

**Ejemplo real** (primera nota del menú, `0x00600078`):

| Dato | Cálculo | Resultado |
|---|---|---|
| Semiperiodo | `0x0060` = 96 muestras | |
| Frecuencia | `42 187,5 / (2·96)` | ≈ **220 Hz** (nota La3) |
| Duración | `0x0078` = 120 ms → `120 · 42` | ≈ 5 040 muestras |

### 6.2 La tabla de punteros

Las primeras 16 palabras de `pacman_songs.mem` son una tabla: en la posición `ID` está la dirección donde empieza esa melodía.

```text
0x00 → 0x10   Menú: Neon Run
0x01 → 0x31   Waka wa (efecto de PAC-MAN al comer)
0x02 → 0x36   Música de PAC-MAN (en bucle)
0x03 → 0x47   Muerte de PAC-MAN
0x04 → 0x65   Música de Snake (en bucle)
0x05 → 0x76   Snake come manzana
0x06 → 0x7B   Snake inicio / nivel
0x07 → 0x81   Snake game over
…
0x0F → 0xDD   Vida extra / moneda
```

### 6.3 Cómo se crean las melodías

El proceso de la melodía es, en orden:

1. **Partitura:** cada sonido se diseñó como una lista de pares (frecuencia, duración), tomando como referencia los sonidos arcade originales ("Neon Run", "Pixel Coin", "Laser Dash", "Power Up" según los comentarios del archivo).
2. **Conversión a semiperiodos:** cada frecuencia se convierte a `semiperiodo = 42 187,5 / (2·f)` y la duración a milisegundos. Esto da el par que va en el `.mem`.
3. **Archivo `.mem`:** se escriben las palabras en hexadecimal, una por línea, con la tabla de punteros al inicio.
4. **ROM en Verilog:** `rtl/song_rom_audio.v` contiene el mismo contenido como una constante de 256 palabras de 32 bits. Yosys la convierte en lógica (no en un bloque de memoria), así que el contenido queda fijo en el bitstream.

**Honestidad sobre el paso 4:** la cabecera de `song_rom_audio.v` dice que se "regenera" a partir del `.mem`. No encontramos en la carpeta un script que haga esa conversión; el archivo se mantiene a mano. Si cambia el `.mem`, hay que actualizar también la constante y luego ejecutar `make clean` antes de sintetizar.

**Nota técnica:** el módulo tiene un parámetro `MEM_FILE` que apunta al `.mem`, pero no se usa. La ROM real es la constante de `song_rom_audio.v`.

### 6.4 Cómo se pide un sonido desde C

El firmware escribe **un solo registro** en `0x0047_0000`:

| Bits | Nombre | Función |
|---|---|---|
| 3:0 | ID | Número del sonido (0 a 15) |
| 4 | PLAY | 1 = empezar |
| 5 | LOOP | 1 = repetir al terminar |
| 6 | STOP | 1 = detener |
| 1 (lectura) | SONANDO | 1 = todavía suena |

```c
AUDIO_REG = (song & 0xF) | AUDIO_PLAY | (loop ? AUDIO_LOOP : 0);
```

Así, `play_event()` del firmware traduce un evento del juego (por ejemplo "comió una manzana") en un ID (por ejemplo 5), y el hardware se encarga del resto.

### 6.5 Cómo suena: la cadena completa

```mermaid
flowchart LR
    C[main.c<br/>AUDIO_REG = id + play] --> SEQ[Secuenciador<br/>perip_audio.v]
    SEQ -->|lee tabla de punteros| ROM[(song_rom_audio<br/>256 × 32 bits)]
    ROM -->|nota: semiperiodo, ms| SEQ
    SEQ -->|onda cuadrada| PCM[Muestra de 16 bits<br/>+6144 o −6144 o 0]
    PCM --> TX[Transmisor I2S<br/>perip_i2s_core.v]
    TX -- BCLK, LRCK, DIN --> AMP[MAX98357A<br/>amplificador]
    AMP --> SPK[Parlante]
```

### 6.6 El secuenciador, paso a paso

La FSM de `perip_audio.v` tiene 6 estados:

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> FETCH_PTR: cmd_play
    FETCH_PTR --> WAIT_PTR: espera 1 ciclo de ROM
    WAIT_PTR --> FETCH_NOTE: rom_addr ← dirección de la melodía
    FETCH_NOTE --> WAIT_NOTE: espera 1 ciclo de ROM
    WAIT_NOTE --> IDLE: 0xFFFFFFFF y loop = 0
    WAIT_NOTE --> FETCH_PTR: 0xFFFFFFFF y loop = 1
    WAIT_NOTE --> PLAY_NOTE: nota válida
    PLAY_NOTE --> FETCH_NOTE: duración agotada → siguiente nota
    PLAY_NOTE --> FETCH_PTR: cmd_play nuevo
```

**Dentro de `PLAY_NOTE`:**

1. Cada vez que el transmisor I2S termina una muestra (`tx_done`), el secuenciador:
   - avanza `half_cnt`; cuando llega a `semiperiodo − 1`, **invierte la polaridad** (`wave_sign`). Esto produce la onda cuadrada.
   - resta 1 a `dur_samples_rem`; cuando llega a 0, pasa a la siguiente nota.
2. La muestra que sale es `+0x1800` (+6 144) o `−0x1800` (−6 144, en complemento a dos `0xE800`), o `0` en silencio.

**Ejemplo:** nota `0x00600078` → cada 96 muestras cambia el signo; como la frecuencia de muestreo es 42 187,5 Hz, cada semionda dura 2,27 ms. Eso da ≈ 220 Hz.

### 6.7 Cómo viaja cada bit por I2S

El transmisor I2S (`perip_i2s_core.v`) convierte cada muestra de 16 bits en una trama de **32 pulsos de BCLK**. El estándar I2S (Philips) saca el bit más significativo primero, y el canal se indica con LRCK.

```text
BCLK : _|‾|_|‾|_|‾|_|‾|  ... (32 pulsos por trama)
LRCK : ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾|____________  (cambia en cada trama)
DIN  : 0 | D15 D14 D13 ... D1 D0 | 0 0 0 ...
       ↑ un bit de retardo a 0 tras el cambio de LRCK
```

| Señal | Qué hace | Frecuencia |
|---|---|---|
| BCLK | Un pulso por bit | 1,35 MHz (27 MHz / 20) |
| LRCK | Canal izquierdo/derecho | 42 187,5 Hz (BCLK / 32) |
| DIN | Datos: `D15` primero | cambia en cada flanco de BCLK |

**En el hardware:** `i2s_controller` tiene 5 estados que deciden si DIN saca `0`, `D[15]` o el bit anterior (`D[i−1]`), y `i2s_datapath` guarda la muestra en un registro de desplazamiento.

**Mono:** el núcleo transmite una sola muestra de 16 bits por trama; el resto de la trama se rellena con ceros según la FSM de `i2s_controller`. El MAX98357A reproduce un solo canal. (Detalle de en qué mitad de la trama cae la muestra: revisar `i2s_controller` en el testbench `tb_i2s_melody.v` del grupo 3 antes de exponerlo como dato definitivo.)

### 6.8 Música del menú y efectos del juego

- **Menú:** `menu_playlist()` toca la lista `{0, 8, 9, 10}` en orden. Cuando una melodía termina (`audio_busy()` = 0), empieza la siguiente.
- **PAC-MAN:** `music_for_mode()` pone la música `2` en bucle.
- **Snake:** pone la música `4` en bucle.
- **Eventos:** `play_event()` lee `console.sound` (generado por el motor: `SOUND_PICKUP`, `SOUND_HIT`, `SOUND_FINISH`, `SOUND_MENU`) y elige el efecto según el juego.

---

## 7. La EEPROM de récords: los bits del I2C

### 7.1 Qué se guarda

| Dato | Bytes | Dirección en la EEPROM |
|---|---|---|
| Récord de PAC-MAN | 2 (little-endian) | `0x0000`, `0x0001` |
| Récord de Snake | 2 | `0x0002`, `0x0003` |

El récord de cada juego es el mayor puntaje de **J1 o J2** (`services.c`). No se guardan nombres.

### 7.2 Un byte en el bus I2C

Escribir el valor `0x34` en la dirección `0x0000` produce esta secuencia en SDA (SCL sube y baja con cada bit):

```text
START │ 1010 000 0 │ ACK │ 0000 0000 │ ACK │ 0000 0000 │ ACK │ 0011 0100 │ ACK │ STOP
        ↑ dirección  W=0   ↑ dirección alta  ↑ dirección baja   ↑ dato 0x34
          del chip 0x50
```

- **START:** SDA baja mientras SCL está en alto.
- **Cada byte:** 8 bits, MSB primero, sobre SCL bajo. Después un **noveno bit de ACK**: el chip baja SDA para decir "recibí".
- **STOP:** SDA sube mientras SCL está en alto.

### 7.3 Cómo se hace en la FPGA

```mermaid
sequenceDiagram
    participant C as main.c
    participant P as perip_i2c (registros)
    participant S as i2c_control (FSM)
    participant D as i2c_datapath (bits)
    participant E as EEPROM
    C->>P: TX_DATA = 0xA0 ; CONTROL = START|WRITE
    P->>S: go = 1 (orden)
    S->>D: ST_1..ST_4: SDA y SCL en secuencia
    D->>E: SDA baja con SCL alto = START
    loop 8 bits + ACK
        S->>D: B_1..B_4: SCL bajo, SDA = bit, SCL alto, muestreo
        D->>E: bit por SDA
    end
    E-->>D: ACK (SDA bajo en el noveno pulso)
    D-->>S: ack_in = 0
    S-->>P: DONE, BUSY = 0
    C->>P: lee STATUS: ACK_IN = 0 (el chip respondió)
```

**Por qué "drenador abierto":** la FPGA nunca pone un 1 en SCL ni SDA. Solo puede **bajar** la línea (`assign i2c_scl = scl_oe ? 0 : z`) o **soltarla** (`z`). El 1 lo pone la resistencia de pull-up de 4,7 kΩ. Así dos dispositivos pueden compartir el cable sin cortocircuito.

**Por qué la FPGA puede esperar:** el sincronizador de `i2c_datapath.v` lee SCL a través de dos flip-flops; si el chip estira el reloj (mantiene SCL bajo), la FSM entra en `SCL_WAIT` y no avanza hasta que SCL suba.

### 7.4 Cómo se escribe un récord desde C

```mermaid
flowchart TB
    A[Fin de partida] --> B[set_result: records = max J1/J2]
    B --> C[records_save_if_changed]
    C --> D{¿Cambió?}
    D -- no --> E[Fin]
    D -- sí --> F[ee_write_byte addr 0x00, byte bajo]
    F --> G[ee_write_byte addr 0x01, byte alto]
    G --> H[Esperar ACK<br/>máx. 500 sondeos]
    H --> I{¿Respondió?}
    I -- sí --> J[ee_saved = valor nuevo]
    I -- no --> K[ee_present = 0<br/>dejar de intentar]
```

Cuando la EEPROM no está conectada, `ee_wait_ack` deja de esperar después de 500 intentos. Así la consola nunca se queda colgada.

---

## 8. Cómo se unió todo: la integración paso a paso

La integración se hizo en capas. Cada capa se probó antes de seguir.

```mermaid
flowchart TB
    L1[1. Periféricos individuales<br/>cada grupo: RTL + simulación] --> L2[2. Contrato común de bus<br/>cs · addr · d_in · d_out · rd · wr]
    L2 --> L3[3. Decodificador chip_select<br/>una dirección por periférico]
    L3 --> L4[4. SOC.v: instancias y cables<br/>todos los cs conectados]
    L4 --> L5[5. top.v y top.cst<br/>pines físicos de la 9K]
    L5 --> L6[6. Firmware en C<br/>main.c une motor y hardware]
    L6 --> L7[7. Verificación<br/>simulación · síntesis · validador de pines]
    L7 --> L8[8. Prueba en placa<br/>pendiente]
```

### 8.1 Contrato común

Todos los periféricos tienen los mismos puertos:

```verilog
module perip_xxx (
    input         clk, rst,     // reloj y reset activo en alto
    input  [31:0] d_in,         // dato que escribe la CPU
    input         cs,           // elegido por el decodificador
    input  [4:0]  addr,         // registro dentro del periférico
    input         rd, wr,       // lectura / escritura
    output [31:0] d_out         // dato leído, 1 ciclo después
    // + pines propios del periférico
);
```

Este contrato permitió integrar periféricos de 6 grupos sin cambiar sus módulos internos.

### 8.2 Qué se conectó en `SOC.v`

| Bloque | Entrada de selección | Dato de lectura | Pines externos |
|---|---|---|---|
| Joystick | `cs[3]` | `joy_dout` → `chip3_dout` | `mcp_*`, `joy_sw_n` |
| Audio | `cs[4]` | `audio_dout` → `chip4_dout` | `audio_bclk`, `audio_lrck`, `audio_sdin` |
| EEPROM | `cs[5]` | `i2c_dout` → `chip5_dout` | `i2c_scl`, `i2c_sda` (inout) |
| Framebuffer | `cs[7]` | `fb_dout` → `chip7_dout` | (vía `hub75_panel`) |
| GPIO | `cs[1]` | `gpio_dout` → `chip1_dout` | LEDs, botones |

### 8.3 Cómo se unió el juego con el panel

El **motor de juego** (grupo 5) escribe en un arreglo `frame` sin saber nada del hardware. El **firmware** (`main.c`, grupo 6) lo conecta con el hardware con tres puentes:

| Puente | Dónde | Qué hace |
|---|---|---|
| Entrada | `read_joysticks()` | Lee `0x0043_0008…0x0043_0018` y arma `Sample` |
| Lógica | `make_input()` + `console_step()` | Traduce a `JoystickInput` y avanza el juego |
| Salida | `present()` | Copia `frame` al framebuffer `0x0048_0000` |
| Audio | `play_event()`, `music_for_mode()` | Escribe el ID de sonido en `0x0047_0000` |
| Menú propio | `unal_draw_menu()`, `unal_draw_result()` | Pantallas que el grupo 6 agregó sobre el motor |

### 8.4 El bucle principal

```mermaid
flowchart TB
    S([Arranque]) --> I[JOY_CTRL = 1<br/>console_init<br/>records_load]
    I --> L{Bucle infinito}
    L --> R[Leer joysticks<br/>0x0043_0000]
    R --> SP{¿Splash?}
    SP -- sí --> ANY{¿Movimiento o botón?}
    ANY -- sí --> SPOFF[splash = 0]
    ANY -- no --> SPD[splash--<br/>dibujar logo]
    SP -- no --> ST[make_input<br/>console_step<br/>records_save_if_changed]
    ST --> M[music_for_mode<br/>play_event]
    M --> DR{¿Qué pantalla?}
    DR -- menú --> DM[unal_draw_menu]
    DR -- resultado --> DRS[unal_draw_result]
    DR -- juego --> DG[console_render]
    SPOFF --> PR
    SPD --> PR
    DM --> PR
    DRS --> PR
    DG --> PR
    PR[present<br/>frame → 0x0048_0000] --> TD[tick_delay]
    TD --> L
```

### 8.5 Los archivos y quién los hizo

| Archivo | Grupo | Función en el bucle |
|---|---|---|
| `grupo2-joystick/…/perip_joystick.v` (copia en `rtl/`) | 2 | Lectura SPI del MCP3008 |
| `grupo3-audio/…/perip_audio.v`, `perip_i2s_core.v` | 3 | Melodías e I2S |
| `grupo4-pantalla/…/hub75_*.v`, `framebuffer` | 4 | Barrido del panel |
| `grupo5-juego-menu/firmware/*.c` | 5 | Motor: `console_step`, `snake.c`, `maze.c`, `draw.c` |
| `grupo1-memoria-externa/…/perip_i2c.v`, `i2c_*.v` | 1 | EEPROM de récords |
| `grupo6-inicio-integracion/soc/chip_select.v`, `SOC.v`, `top.v`, `top.cst` | 6 | Integración |
| `grupo6-inicio-integracion/soc/firmware/main.c`, `unal_menu.c` | 6 | Puentes y pantallas propias |

---

## 9. Verificación: qué se probó y cómo

| Prueba | Comando | Qué comprueba | Resultado |
|---|---|---|---|
| Compilar firmware | `make firmware` | Código C con el toolchain RISC-V, cabe en 32 KB | OK, 15 015 bytes |
| Simular SoC | `make sim` | Arranca, dibuja un cuadro (4096 escrituras) | PASS |
| Simular con EEPROM | `make sim-eeprom` | Lee 4 bytes de récord, el chip responde y no cambia su contenido | PASS |
| Síntesis y place & route | `make syn` | Genera `top.fs` para GW1NR-9 | OK, Fmax 56 MHz (> 27 MHz) |
| Validar pines | `validar_pines.py` | Revisa `top.cst` | 0 errores, 15 avisos |

**Lo que NO se probó todavía:**

- **Escribir un récord nuevo:** la simulación no termina una partida.
- **Audio, joystick y panel en la placa con este bitstream.** Las simulaciones de cada grupo sí se hicieron por separado.
- **La EEPROM física.** Falta cablearla.
- **La velocidad del juego.** Depende de `FRAME_DELAY_LOOPS`, que es provisional.

### 9.1 Un error que encontramos y corregimos

Al simular la EEPROM, el firmware se quedaba esperando el bus para siempre. La investigación mostró que el paso de Yosys que aplana el diseño (para Icarus) convertía las líneas de drenador abierto (`z`) en `0`. Así la simulación veía SDA y SCL siempre bajos y el chip nunca respondía.

La síntesis real no tenía el problema. La corrección fue agregar el pase `tribuf` al aplanado (`Makefile`, regla `build/SOC_flat.v`), que conserva el `z`. Es un buen ejemplo de por qué una simulación puede fallar sin que el diseño esté mal.

---

## 10. Pendientes

1. Cablear la EEPROM en la protoboard (pines 31 y 32, pull-ups de 4,7 kΩ).
2. Programar `build/top.fs` y verificar arranque, panel, audio y joystick.
3. Jugar una partida con la EEPROM y comprobar que el récord sobrevive al apagar.
4. Calibrar `FRAME_DELAY_LOOPS` o reemplazarlo por un temporizador por hardware.
5. Confirmar que el montaje no usa la LCD integrada (pines 31 y 32 comparten red con RGBINIT).
6. Documentar el origen de la ROM de melodías: crear un script que genere `song_rom_audio.v` desde `pacman_songs.mem`, para no mantenerla a mano.
