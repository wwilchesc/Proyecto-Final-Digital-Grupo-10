# 05 · Botones, LEDs y UART (de la placa)

**Dueño:** Grupo 6 (`grupo6-inicio-integracion/soc/top.v`). Pines confirmados en `soc/top.cst`.
**Estado:** confirmado, con dos puntos por verificar (sección 4).

Estos elementos vienen en la placa. No se cablean a mano; solo se asignan a la FPGA.

## 1. Tabla de pines

| Señal en el top | Pin FPGA | Elemento | Activo | Nivel declarado |
|---|---|---|---|---|
| `btn[0]` | 4 | Botón S1 (según `top.cst`) | bajo | LVCMOS33 |
| `btn[1]` | 3 | Botón S2 (según `top.cst`) | bajo | LVCMOS33 |
| `led[0]` | 10 | LED 1 de la placa | bajo | LVCMOS33 |
| `led[1]` | 11 | LED 2 | bajo | LVCMOS33 |
| `led[2]` | 13 | LED 3 | bajo | LVCMOS33 |
| `led[3]` | 14 | LED 4 | bajo | LVCMOS33 |
| `led[4]` | 15 | LED 5 | bajo | LVCMOS33 |
| `led[5]` | 16 | LED 6 | bajo | LVCMOS33 |
| `uart_tx` | 17 | TX hacia el puente USB (BL702) | salida | LVCMOS33 |
| `uart_rx` | 18 | RX desde el puente USB (BL702) | entrada | LVCMOS33 |

El top invierte los botones y los LEDs: `botones = ~btn` y `led = ~leds_pos`. Así, en el SoC, 1 significa presionado o encendido.

## 2. Diagrama

```mermaid
flowchart LR
    subgraph PLACA["Tang Nano 9K (elementos de la placa)"]
        S1["S1 · pin 4"]
        S2["S2 · pin 3"]
        LD["LED1..6 · pines 10 11 13 14 15 16"]
        BL["Puente BL702 (USB)"]
    end
    FPGA["FPGA (top)"]
    S1 --> FPGA
    S2 --> FPGA
    FPGA --> LD
    FPGA <-->|"TX 17 · RX 18"| BL
    BL <--> PC["PC por USB"]
```

## 3. Uso en el software

- La UART (17, 18) es el canal de consola: el PC habla con el SoC por el USB de la placa.
- Los botones alimentan el registro GPIO `0x0041_0000` (`+0x08` BOTONES). Los LEDs se escriben en `+0x04`.

## 4. Verificación

1. Validar pines: `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`. Debe marcar avisos (no errores) en 3, 4, 17 y 18.
2. Con el bitstream cargado, cada pulsador debe encender o apagar su efecto en el firmware; los LEDs deben responder al GPIO.
3. Por la UART debe verse el mensaje de arranque en el terminal del PC.

## 5. Por verificar

- **Nombre de S1 y S2.** El esquemático rotula el pin 3 como `BUTTON_S1` y el 4 como `JTAG_SEL_S2`. El `top.cst` asigna `btn[0]` (S1) al pin 4. Verificar cuál pulsador lleva la etiqueta S1 en la placa y documentarlo.
- **Nivel de los botones.** Los pines 3 y 4 están en el banco de 1,8 V. El `top.cst` los declara como `LVCMOS33`. Verificar que la síntesis y la placa lo aceptan.
