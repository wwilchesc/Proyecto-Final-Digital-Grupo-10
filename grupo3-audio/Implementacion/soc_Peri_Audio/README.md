# Audio en el SoC FemtoRV: cómo usar los sonidos desde C

Esta guía explica cómo reproducir los sonidos desde un programa en C. Todos los comandos se ejecutan desde esta carpeta (`grupo3-audio/Implementacion/soc_Peri_Audio/`).

## Archivos importantes

| Archivo | Para qué sirve |
| --- | --- |
| `firmware/soc.h` | Dirección del periférico y funciones `audio_play`, `audio_stop` y `audio_is_playing` |
| `firmware/audio_test.c` | Programa de prueba que recorre los 16 sonidos |
| `pacman_songs.mem` | Notas de los 16 sonidos (se cargan en la FPGA al sintetizar) |
| `rtl/perip_audio.v` | Periférico MMIO: lee las notas y genera la onda cuadrada |
| `rtl/perip_i2s_core.v` | Transmisor I2S hacia el MAX98357A |
| `rtl/SOC.v`, `rtl/chip_select.v` | Conexión del periférico con el FemtoRV |
| `boards/tangnano9k/tangnano9k.cst` | Asignación de pines |

## Dónde está la integración

Los enlaces apuntan a la versión del código en el commit `e510990`. Si el código cambia, hay que actualizarlos.

| Archivo | Líneas | Qué hay |
| --- | --- | --- |
| `rtl/SOC.v` | [34–37](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/SOC.v#L34-L37) | Salidas I2S del módulo `SOC` |
| `rtl/SOC.v` | [71](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/SOC.v#L71) | Señal de selección `cs_audio` |
| `rtl/SOC.v` | [78](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/SOC.v#L78) | Cable de lectura `audio_dout` |
| `rtl/SOC.v` | [86](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/SOC.v#L86) | `audio_dout` entra al decodificador |
| `rtl/SOC.v` | [145–162](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/SOC.v#L145-L162) | Instancia del periférico `per_audio` |
| `rtl/chip_select.v` | [27](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/chip_select.v#L27) | Dirección `0x0047_xxxx` |
| `rtl/chip_select.v` | [34](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/chip_select.v#L34) | Valor de `cs` para el audio |
| `rtl/chip_select.v` | [44](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/chip_select.v#L44) | Activación de `cs` con esa dirección |
| `rtl/chip_select.v` | [56](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/rtl/chip_select.v#L56) | Dato de lectura hacia el procesador |
| `firmware/soc.h` | [89–95](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/firmware/soc.h#L89-L95) | Dirección y bits del registro |
| `firmware/soc.h` | [97–108](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/firmware/soc.h#L97-L108) | Funciones `audio_play`, `audio_stop` y `audio_is_playing` |
| `boards/tangnano9k/top_tangnano9k.v` | [20–23](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/boards/tangnano9k/top_tangnano9k.v#L20-L23) | Puertos físicos `bclk`, `lrck` y `sdin` |
| `boards/tangnano9k/top_tangnano9k.v` | [40–42](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/boards/tangnano9k/top_tangnano9k.v#L40-L42) | Conexión de esos puertos con el SoC |
| `boards/tangnano9k/tangnano9k.cst` | [37–45](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/boards/tangnano9k/tangnano9k.cst#L37-L45) | Asignación de pines |
| `Makefile` | [49](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/blob/e51099034965bbaefc1700c29339e99592012b5e/grupo3-audio/Implementacion/soc_Peri_Audio/Makefile#L49) | Incluye los `rtl/perip_*.v` en la compilación |

## Conexión del MAX98357A

| Pin del módulo | Conectar a |
| --- | --- |
| BCLK | Pin 35 |
| LRC | Pin 36 |
| DIN | Pin 37 |
| VIN | 3,3 V o 5 V |
| GND | GND de la Tang Nano 9K |
| SD | El audio se envía por el canal izquierdo. |
| GAIN | Define el volumen (ver abajo) |

## Volumen con el pin GAIN

El volumen se ajusta solo por hardware. La amplitud digital es fija.

| Conexión de GAIN | Ganancia |
| --- | --- |
| A VIN con resistencia de 100 kΩ | 3 dB (la más baja) |
| Directo a VIN | 6 dB |
| Sin conectar | 9 dB |
| Directo a GND | 12 dB |
| A GND con resistencia de 100 kΩ | 15 dB (la más alta) |

Conviene desconectar la alimentación antes de cambiar el cableado.

## Registro del periférico

Dirección: `0x0047_0000` (un solo registro de 32 bits).

**Escritura**

| Bits | Nombre | Función |
| --- | --- | --- |
| 3:0 | `song_id` | Sonido a reproducir (0 a 15) |
| 4 | play | 1 = empezar a reproducir |
| 5 | loop | 1 = repetir sin parar |
| 6 | stop | 1 = detener |

**Lectura**

| Bit | Nombre | Función |
| --- | --- | --- |
| 0 | `tx_busy` | 1 mientras se transmite una trama I2S |
| 1 | `song_playing` | 1 mientras hay un sonido en curso |

## Lista de sonidos

| ID | Juego | Sonido | Duración aprox. | Uso sugerido |
| --- | --- | --- | --- | --- |
| 0 | Pac-Man | Intro | 3,84 s | Una vez |
| 1 | Pac-Man | Waka "wa" | 0,17 s | Alternar con el 11 |
| 2 | Pac-Man | Comer fantasma | 0,45 s | Una vez |
| 3 | Pac-Man | Muerte | 2,11 s | Una vez |
| 4 | Snake | Giro arriba | 0,14 s | Una vez |
| 5 | Snake | Comer manzana | 0,17 s | Una vez |
| 6 | Snake | Inicio / nivel | 0,36 s | Una vez |
| 7 | Snake | Choque / game over | 0,38 s | Una vez |
| 8 | Snake | Giro abajo | 0,14 s | Una vez |
| 9 | Snake | Giro izquierda | 0,14 s | Una vez |
| 10 | Snake | Giro derecha | 0,14 s | Una vez |
| 11 | Pac-Man | Waka "ka" | 0,17 s | Alternar con el 1 |
| 12 | Pac-Man | Sirena de fondo | 0,80 s | En bucle |
| 13 | Pac-Man | Fantasmas asustados | 0,22 s | En bucle |
| 14 | Pac-Man | Fruta / bonus | 0,42 s | Una vez |
| 15 | General | Vida extra / moneda | 0,47 s | Una vez |

## Cómo usarlo en un archivo `.c`

Basta con incluir `soc.h`.

| Función | Qué hace |
| --- | --- |
| `audio_play(id, loop)` | Reproduce el sonido `id`. Con `loop = 1` se repite |
| `audio_stop()` | Detiene el sonido |
| `audio_is_playing()` | Devuelve 1 si todavía está sonando |

### Reproducir un sonido sin detener el programa

```c
audio_play(5, 0);      // Comer manzana. El programa sigue de inmediato
```

### Esperar a que termine

```c
audio_play(0, 0);                // Intro
while (audio_is_playing()) {}    // Espera hasta que acabe
```

### Sonido en bucle

```c
audio_play(12, 1);     // Sirena de fondo
// ... el juego sigue ...
audio_stop();
```

No use `while (audio_is_playing())` con un sonido en bucle: nunca termina hasta llamar a `audio_stop()`.

### Programa mínimo

```c
#include "soc.h"

int main(void) {
  audio_play(6, 0);                // Sonido de inicio
  while (audio_is_playing()) {}
  while (1) {}
}
```

### Cosas a tener en cuenta

- Solo suena **un sonido a la vez**. Un `audio_play` nuevo reemplaza al que está sonando, incluida la música en bucle.
- Para disparar un sonido hace falta el bit play. Escribir solo el número (`AUDIO_CTRL = 5;`) no reproduce nada. Use `audio_play`.

## Conexión con el juego (propuesta, pendiente de integrar)

El firmware del Grupo 5 pide sonidos mediante `play_sound(context, event)`. Esta es una forma de conectarlo, que se debe acordar con los grupos 5 y 6:

```c
#include "soc.h"
#include "console.h"   // Del Grupo 5: define el tipo Sound

static void play_sound(void *context, Sound event) {
  (void)context;
  switch (event) {
    case SOUND_MENU:   audio_play(15, 0); break;
    case SOUND_PICKUP: audio_play(5, 0);  break;
    case SOUND_HIT:    audio_play(7, 0);  break;
    case SOUND_FINISH: audio_play(6, 0);  break;
    default: break;
  }
}
```

Con solo estos cuatro eventos no se distingue entre Pac-Man y Snake. Para usar los 16 sonidos habría que ampliar los eventos o revisar qué juego está activo.

## Probar los sonidos en la tarjeta

```bash
make syn BOARD=tangnano9k PROG=audio_test      # Compila y sintetiza
make config BOARD=tangnano9k                   # Carga la FPGA
make terminal BOARD=tangnano9k                 # Muestra el nombre de cada sonido
```

Para salir de la terminal: `Ctrl-a Ctrl-x`. El botón S1 reinicia el programa.

Para probar otro programa, guárdelo en `firmware/` y cambie `PROG` por su nombre sin `.c`.

## Modificar los sonidos

Cada nota de `pacman_songs.mem` es una palabra de 32 bits:

- **Bits 31:16:** semiperiodo en muestras. Frecuencia ≈ 42187,5 / (2 × semiperiodo). El valor 0 es silencio.
- **Bits 15:0:** duración en milisegundos.
- `FFFFFFFF` marca el final de un sonido.

Las primeras 16 palabras indican dónde empieza cada sonido. Si se agregan o quitan notas, hay que actualizar esas direcciones.

Después de editar el archivo, ejecute `make clean` antes de sintetizar, porque `make` no detecta cambios en el `.mem`. `make clean` borra `build/` y `firmware.hex`.
