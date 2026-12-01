# Grupo 1 · Memoria externa: entrega para la integración

Esta carpeta tiene **solo lo que hace falta para meter la memoria externa en el SoC**: el Verilog, los pines de la Tang Nano 9K y las funciones en C. Las pruebas, los testbenches y los diagramas siguen en el resto de la carpeta del grupo 1, por si se necesitan.

```
integracion/
├── README.md              este documento
├── rtl/                   los 7 archivos de Verilog del periférico
├── pines/tang_nano_9k.cst los pines para copiar en el top.cst del SoC
└── firmware/              spi_flash.h e i2c_eeprom.h para el programa en C
```

## Video de la prueba en placa

[**Ver el video (13 s)**](../docs/evidencia/prueba_placa_25k.mp4)

| Montaje | Reporte en la terminal |
| --- | --- |
| ![Montaje de la prueba](../docs/evidencia/prueba_placa_25k_montaje.jpg) | ![Reporte por la UART](../docs/evidencia/prueba_placa_25k_reporte.jpg) |

El video muestra la prueba en la **Tang Primer 25K**, que era la tarjeta que teníamos. La FPGA, sin procesador, usa los dos periféricos y manda el resultado por la UART cada 5 segundos:

- **SPI (Flash):** lee el JEDEC ID de la Flash, borra un sector, graba un byte, lo vuelve a leer y lee un cuarto byte seguido (MANTENER y CONTINUAR).
- **I2C (EEPROM 24LC256):** comprueba que la EEPROM responde en la dirección 0x50, graba un byte en la dirección 0x0010 y lo vuelve a leer, revisa que SCL y SDA estén en 1 en reposo y busca qué direcciones del bus responden.

En cada corrida el byte de prueba cambia, por eso en el video se ve que los números suben: los datos se escriben y se leen de verdad en las dos memorias. El resultado es **SPI: OK e I2C: OK**. El código del periférico es el mismo que está en `rtl/`; para la Tang Nano 9K solo cambian el reloj (27 MHz), los pines y el divisor del I2C. La versión de la 9K está compilada y simulada, pero no la probamos en placa porque no tenemos esa tarjeta.

---

## 1. Qué hace el periférico

La consola necesita dos memorias que no se borren al apagar:

| Memoria | Dónde está | Protocolo | Para qué | Dirección en el mapa |
| --- | --- | --- | --- | --- |
| Flash P25Q32 (32 Mbit) | Ya viene **soldada en la Tang Nano 9K** | SPI | Datos grandes (por ejemplo, gráficos) | `0x0042_0000` |
| EEPROM 24LC256 (32 KB) | Chip aparte, en la protoboard | I2C | Récords de los juegos | `0x0046_0000` |

El procesador no habla SPI ni I2C. Lo que hace es **escribir y leer registros** (posiciones de memoria) del periférico, y el hardware se encarga de generar las señales del protocolo. El programa funciona así:

1. Escribe los datos de la operación (dirección, byte a grabar).
2. Escribe la orden en el registro CONTROL.
3. Lee el registro STATUS hasta que BUSY sea 0 (sondeo).
4. Lee el resultado (RDATA en el SPI, RX_DATA en el I2C).

## 2. Los archivos de Verilog (`rtl/`)

Cada controlador está separado en **control** (la máquina de estados que decide qué hacer) y **datapath** (los registros y contadores que hacen el trabajo).

| Archivo | Qué hace |
| --- | --- |
| `memoria_externa.v` | Módulo de arriba. Recibe las señales del bus del FemtoRV32, decide si la dirección es `0x0042` (SPI) o `0x0046` (I2C) y devuelve el dato leído del periférico que corresponde. |
| `perip_spi.v` | Los registros del SPI (CONTROL, ADDR, WDATA, RDATA, STATUS, CLK_DIV). Instancia el control y el datapath del SPI. |
| `spi_control.v` | Máquina de 9 estados del SPI: baja CS, manda el comando, la dirección y los datos, y vuelve a subir CS. |
| `spi_datapath.v` | Registro de desplazamiento de 32 bits (MOSI es el bit 31), contador de bits, registro de lectura y divisor del reloj SCK. |
| `perip_i2c.v` | Los registros del I2C (CONTROL, TX_DATA, RX_DATA, STATUS, CLK_DIV) y los pines SCL y SDA de drenador abierto. |
| `i2c_control.v` | Máquina de estados del I2C: genera START, STOP y los 9 bits de cada byte (8 de dato y 1 de ACK), en 4 cuartos por bit. |
| `i2c_datapath.v` | Divisor del reloj SCL, contador de bits, registros de envío y recepción, bit de ACK y sincronizadores de SCL y SDA. |

### Cómo funciona el SPI (Flash)

- Trabaja en **modo 0**: SCK en reposo vale 0, el dato sale por MOSI antes del flanco de subida y el dato de MISO se lee en ese mismo flanco.
- Una operación tiene hasta 3 partes: **comando** (8 bits), **dirección** (24 bits) y **datos** (hasta 3 bytes). Por ejemplo, el JEDEC ID es solo comando más 3 bytes de datos, y una lectura es comando 0x03, dirección y datos.
- **MANTENER** deja CS en 0 al terminar, y **CONTINUAR** sigue leyendo sin volver a mandar comando ni dirección. Así se leen bloques largos de 3 en 3 bytes.
- La velocidad es SCK = f_clk / (2·(CLK_DIV + 1)). Con 27 MHz y CLK_DIV = 1, que es el valor de reset, da 6,75 MHz.

### Cómo funciona el I2C (EEPROM)

- **Drenador abierto:** la FPGA nunca pone un 1 en SCL ni en SDA. Para un 0 baja la línea, y para un 1 la suelta y la resistencia de pull-up la sube. Por eso son obligatorias las dos resistencias de 4,7 kΩ.
- Cada escritura en CONTROL es **una sola orden**: START, escribir un byte, leer un byte o STOP. El programa arma la transacción completa con varias órdenes seguidas.
- Al escribir un byte, el bit 9 es el **ACK** de la EEPROM: STATUS.ACK_IN = 0 significa que respondió.
- La velocidad es SCL = f_clk / (4·(CLK_DIV + 1)). **A 27 MHz el programa tiene que escribir `CLK_DIV = 67` al arrancar** para quedar por debajo de 100 kHz. El valor de reset (124) está calculado para 50 MHz; también funciona, pero más lento.

### Registros

**SPI, base `0x0042_0000`**

| Dirección | Registro | Bits |
| --- | --- | --- |
| `+0x00` | CONTROL | bit0 START · bit1 RW (1 = grabar) · bits 15:8 COMANDO · bit16 SIN_DIR · bits 18:17 NB (bytes a leer, 0 a 3) · bit19 MANTENER · bit20 CONTINUAR |
| `+0x04` | ADDR | Dirección de 24 bits en la Flash |
| `+0x08` | WDATA | Byte a grabar |
| `+0x0C` | RDATA | Dato leído (hasta 3 bytes) |
| `+0x10` | STATUS | bit0 BUSY · bit1 DONE · bit2 CS_ACTIVO |
| `+0x14` | CLK_DIV | Divisor de SCK (reset 1) |

**I2C, base `0x0046_0000`**

| Dirección | Registro | Bits |
| --- | --- | --- |
| `+0x00` | CONTROL | bit0 START · bit1 STOP · bit2 WRITE · bit3 READ · bit4 NACK (para el último byte de una lectura) |
| `+0x04` | TX_DATA | Byte a enviar |
| `+0x08` | RX_DATA | Byte recibido |
| `+0x0C` | STATUS | bit0 BUSY · bit1 ACK_IN (0 = respondió) · bit2 DONE |
| `+0x10` | CLK_DIV | Divisor de SCL (reset 124; **escribir 67 a 27 MHz**) |

Mientras BUSY = 1 el periférico ignora las escrituras, así que siempre hay que esperar a que termine antes de dar la siguiente orden.

## 3. Cómo conectarlo en el SoC

Los dos periféricos cumplen el contrato común del proyecto (`cs`, `rd`, `wr`, `addr`, `d_in`, `d_out`, con el dato leído un ciclo después). Hay dos formas de conectarlos; cualquiera de las dos sirve.

**Opción A: con el `chip_select` del SoC.** Se instancian `perip_spi` y `perip_i2c` como cualquier otro periférico, cada uno con su bit de `cs`:

```verilog
perip_spi u_spi (
    .clk(clk), .rst(!resetn),
    .cs(cs_spi),               // mem_addr[31:16] == 16'h0042
    .rd(mem_rstrb), .wr(|mem_wmask),
    .addr(mem_addr[4:0]), .d_in(mem_wdata), .d_out(d_out_spi),
    .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_cs_n(spi_cs_n),
    .spi_miso(spi_miso),
    .spi_wp_n(), .spi_hold_n()   // la 9K no tiene estos pines: sin conectar
);

perip_i2c u_i2c (
    .clk(clk), .rst(!resetn),
    .cs(cs_i2c),               // mem_addr[31:16] == 16'h0046
    .rd(mem_rstrb), .wr(|mem_wmask),
    .addr(mem_addr[4:0]), .d_in(mem_wdata), .d_out(d_out_i2c),
    .i2c_scl(i2c_scl), .i2c_sda(i2c_sda)   // inout en el top
);
```

**Opción B: con `memoria_externa.v`.** Este módulo ya trae su propio decodificador para `0x0042` y `0x0046`. Se conecta directo al bus del procesador y devuelve `mem_rdata` (vale 0 si la lectura no es suya) y `sel`.

```verilog
memoria_externa u_mem (
    .clk(clk), .rst(!resetn),
    .mem_addr(mem_addr), .mem_wdata(mem_wdata),
    .mem_wmask(mem_wmask), .mem_rstrb(mem_rstrb),
    .mem_rdata(rdata_mem), .sel(sel_mem),
    .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_cs_n(spi_cs_n),
    .spi_miso(spi_miso), .spi_wp_n(), .spi_hold_n(),
    .i2c_scl(i2c_scl), .i2c_sda(i2c_sda)
);
```

**Cuidados:**

- El reset del periférico es **activo en alto**: hay que pasarle `!resetn`.
- En el decodificador del SoC, `0x0042` y `0x0046` tienen que tener su propia entrada. Si no, esas direcciones caen en la RAM y el programa lee basura sin dar ningún error.
- En el top, `i2c_scl` e `i2c_sda` se declaran como **`inout`**.
- La Flash de la 9K está en los pines MSPI (59 a 62). Para usarlos hay que activar **"Use MSPI as regular IO"** en Gowin IDE, o la opción equivalente de `gowin_pack` si se usa Apicula.

## 4. Pines en la Tang Nano 9K (`pines/tang_nano_9k.cst`)

| Señal | Pin | Va a | Nota |
| --- | --- | --- | --- |
| `spi_sck` | 59 | Flash de la tarjeta | Ya está conectada en la placa, no hay que cablear nada |
| `spi_cs_n` | 60 | Flash de la tarjeta | Ídem |
| `spi_mosi` | 61 | Flash de la tarjeta | Ídem |
| `spi_miso` | 62 | Flash de la tarjeta | Ídem |
| `i2c_scl` | 31 | Pin 6 de la 24LC256 | Con pull-up de 4,7 kΩ a 3,3 V |
| `i2c_sda` | 32 | Pin 5 de la 24LC256 | Con pull-up de 4,7 kΩ a 3,3 V |

Los pines 31 y 32 están en un banco de 3,3 V y no los usa ningún otro grupo según la tabla de integración. **El grupo 6 tiene que confirmarlos** antes de cablear.

## 5. Componentes, alimentación y conexión

**Alimentación: todo a 3,3 V, sacado de la misma Tang Nano 9K. No necesita fuente externa.**

| Componente | Cantidad | Para qué |
| --- | --- | --- |
| EEPROM 24LC256, encapsulado DIP de 8 pines | 1 | Guardar los récords (32 KB que no se borran al apagar) |
| Resistencia de 4,7 kΩ | 2 | Pull-up de SCL y de SDA (sin ellas el I2C no funciona) |
| Condensador cerámico de 100 nF | 1 | Desacople entre VCC y GND, lo más cerca posible del chip |
| Cables de conexión | 6 | 3,3 V, GND, SCL y SDA desde la tarjeta |
| Flash SPI | — | No se compra: es la P25Q32 que ya trae la 9K |

- **Consumo:** la 24LC256 gasta como máximo unos 3 mA mientras graba y menos de 1 mA leyendo, y cada pull-up consume menos de 1 mA cuando la línea está en 0. En total son **menos de 5 mA**, que la tarjeta da sin problema.
- **Espacio:** cabe en una mini protoboard de 170 puntos (unos 4,5 × 3,5 cm) o en un pedazo pequeño de PCB.
- **Tierra:** el GND de la EEPROM tiene que ser el mismo GND de la tarjeta.

**Conexión de la 24LC256** (vista desde arriba, con la muesca a la izquierda):

```
          pin 8      pin 7     pin 6        pin 5
          VCC        WP        SCL          SDA
           │          │         │            │
         3,3 V       GND      pin 31       pin 32      ← de la Tang Nano 9K
                               │            │
                            4,7 kΩ        4,7 kΩ
                               │            │
                             3,3 V        3,3 V
        ┌───────────────────────────────────────┐
       (│               24LC256                  │
        └───────────────────────────────────────┘
          pin 1      pin 2     pin 3        pin 4
          A0         A1        A2           GND
           │          │         │            │
          GND        GND       GND          GND

   Condensador de 100 nF entre el pin 8 (VCC) y el pin 4 (GND)
```

- **A0, A1 y A2 a GND:** la dirección de la EEPROM queda en **0x50**.
- **WP a GND:** permite grabar. Con WP en 3,3 V la memoria queda solo de lectura.
- **Con la muesca a la izquierda, el pin 1 queda abajo a la izquierda.** Si el chip se pone al revés, VCC y GND quedan invertidos y el chip se puede dañar. Nos pasó en la prueba: la primera EEPROM quedó dañada y no respondía en ninguna dirección; con una nueva funcionó de inmediato.
- En la protoboard, el chip tiene que quedar **encima del canal del medio**, con una fila de patas a cada lado.

## 6. Cómo usarlo desde C (`firmware/`)

Hay que incluir los dos archivos y, al arrancar, ajustar el divisor del I2C:

```c
#include "spi_flash.h"
#include "i2c_eeprom.h"

int main(void)
{
    I2C_CLK_DIV = 67;                         /* I2C < 100 kHz con 27 MHz */

    /* EEPROM: grabar y leer un byte */
    eeprom_write(0x0010, 0x5A);               /* devuelve 0 si respondió */
    uint8_t dato = eeprom_read(0x0010);       /* debe dar 0x5A */

    /* Flash: identificar el chip y leer */
    uint32_t id  = spi_jedec_id();            /* fabricante y tamaño */
    uint32_t tres = spi_read(0x000000, 3);    /* 3 bytes desde la dirección 0 */
    uint8_t buf[16];
    spi_read_block(0x000000, buf, 16);        /* bloque de 16 bytes */

    /* ... */
}
```

| Función | Qué hace |
| --- | --- |
| `eeprom_write(dir, dato)` | Graba un byte en la EEPROM y espera a que termine de grabar (hasta 5 ms). |
| `eeprom_read(dir)` | Lee un byte de la EEPROM (lectura aleatoria con START repetido). |
| `spi_jedec_id()` | Lee el identificador de la Flash: fabricante, tipo y tamaño. |
| `spi_read(dir, n)` | Lee de 1 a 3 bytes de la Flash. |
| `spi_read_block(dir, buf, len)` | Lee un bloque de cualquier tamaño usando MANTENER y CONTINUAR. |
| `spi_write_byte(dir, dato)` | Graba un byte en la Flash. El sector tiene que estar borrado antes. |

**Pendiente con el grupo 5:** el formato de la tabla de récords (top 5 por juego con iniciales) y la dirección donde empieza en la EEPROM.

## 7. Cómo se verificó

- **Simulación** con Icarus Verilog y modelos de la Flash y la EEPROM:
  - SPI: 53 comprobaciones, 0 errores.
  - I2C: 36 comprobaciones, 0 errores.
  - Bloque completo con el bus del FemtoRV32: 10 comprobaciones, 0 errores.
  - Prueba en placa simulada para la 9K: 9 comprobaciones, 0 errores.

  Los bancos están en [`../sim/`](../sim).
- **Gowin** para la Tang Nano 9K: compila sin errores y cumple tiempos con el reloj de 27 MHz.
- **En placa:** la prueba del video, en la Tang Primer 25K. Detalles y problemas encontrados en [`../fpga/README.md`](../fpga/README.md#resultado-en-la-tang-primer-25k).
