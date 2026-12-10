# 01 · Panel HUB75 64×64

**Dueño del RTL:** Grupo 4 (`grupo4-pantalla/`), integrado en `grupo6-inicio-integracion/rtl/perip_hub75.v`.
**Estado de pines:** reubicación mínima propuesta: **4 de 14 pines cambian**. Joystick, EEPROM y audio no se mueven.
**Dirección en el bus:** framebuffer `0x0048_0000` (escritura), control `0x004C_0000`.

## 1. Tabla de pines

Pin actual = el que usó el Grupo 4 en `PRUEBA_2` (verificado en placa). Pin propuesto = el que queda para conectar la pantalla.

| Señal en el top | Pin actual (Grupo 4) | **Pin propuesto** | Nota |
|---|---|---|---|
| `hub_r1` | 25 | **25** | Sin cambio |
| `hub_g1` | 26 | **26** | Sin cambio |
| `hub_b1` | 27 | **27** | Sin cambio |
| `hub_r2` | 28 | **28** | Sin cambio |
| `hub_g2` | 29 | **29** | Sin cambio |
| `hub_b2` | 30 | **30** | Sin cambio |
| `hub_addr[0]` | 33 | **33** | Sin cambio (A) |
| `hub_addr[1]` | 34 | **34** | Sin cambio (B) |
| `hub_addr[2]` | 40 | **40** | Sin cambio (C) |
| `hub_addr[3]` | 35 | **39** | Cambia (D). Tarjeta TF (MISO): válido sin tarjeta TF |
| `hub_addr[4]` | 41 | **63** | Cambia (E). Red RGB_INIT: sin LCD integrada, libre |
| `hub_clk` | 42 | **76** | Cambia (CLK). Red SPILCD: sin LCD integrada, libre |
| `hub_lat` | 51 | **77** | Cambia (LAT). Red SPILCD: sin LCD integrada, libre |
| `hub_oe` | 53 | **53** | Sin cambio (OE) |

Señal HUB75: R1, G1, B1, R2, G2, B2 (color), A, B, C, D, E (fila), CLK, LAT, OE.
Nivel lógico de la FPGA: 3,3 V. El panel requiere 5 V y adaptación de nivel (ver `top.v`).

Los pines propuestos salen al header (pinmap oficial de Sipeed) y están en bancos de 3,3 V. No coinciden con joystick (48, 49, 54 a 57), EEPROM (31, 32) ni audio (36 a 38). Tampoco con pines HDMI (68 a 75).

## 1.1 Conector del panel (16 pines)

Numeración según el documento del Grupo 4 (`grupo4-pantalla/docs/06-pinout-fotografiado.md`). Pin 12 se rotula `NC`, no `D`.

| Pin conector | Etiqueta en el panel | FPGA actual (Grupo 4) | **FPGA propuesta** | Nota |
|---|---|---|---|---|
| 1 | R1 | 25 | **25** | |
| 2 | G1 | 26 | **26** | |
| 3 | B1 | 27 | **27** | |
| 4 | GND | GND común | GND común | |
| 5 | R2 | 28 | **28** | |
| 6 | G2 | 29 | **29** | |
| 7 | B2 | 30 | **30** | |
| 8 | E | 41 | **63** | |
| 9 | A | 33 | **33** | |
| 10 | B | 34 | **34** | |
| 11 | C | 40 | **40** | |
| 12 | **NC** (D en HUB75 estándar) | 35 | **39** | **Bloqueante:** ver abajo |
| 13 | CLK | 42 | **76** | |
| 14 | LAT | 51 | **77** | |
| 15 | OE | 53 | **53** | |
| 16 | GND | GND común | GND común | |

**Bloqueante: pin 12.** En la tabla anterior, D se conecta al pin 12, pero el panel lo rotula `NC`. Si ese contacto no llega al circuito de filas, la fila D (bit 4 del barrido) no funciona y el panel no barre bien. Antes de cablear, medir con multímetro (con la placa desenergizada) si el pin 12 tiene continuidad con el circuito de filas o con el pin 11 (C).

## 2. Diagrama de conexión

```mermaid
flowchart LR
    subgraph FPGA["Tang Nano 9K (header)"]
        P1["25..30 · 33 · 34 · 40 · 53<br/>R1 G1 B1 R2 G2 B2 · A B C · OE"]
        P2["39 · 63 · 76 · 77<br/>D · E · CLK · LAT (cambian)"]
    end
    subgraph AD["Adaptador de nivel 3,3 V → 5 V"]
        L["búferes"]
    end
    subgraph HUB["Panel HUB75 64×64"]
        H["R1 G1 B1 R2 G2 B2<br/>A B C D E<br/>CLK LAT OE<br/>GND"]
    end
    P1 --> L
    P2 --> L
    L --> H
    FUENTE["Fuente 5 V (panel)"] --> HUB
    GND["GND común"] --- FPGA
    GND --- AD
    GND --- HUB
```

## 3. Pasos de cableado

1. Desconectar de la FPGA las cuatro señales que cambian (pin 35, 41, 42 y 51). Verificar primero el pin 12 (bloqueante).
2. Conectarlas a 39, 63, 76 y 77 a través del adaptador de nivel.
3. Dejar sin cambio las demás (25 a 30, 33, 34, 40, 53).
4. Conectar los dos GND del panel (pines 4 y 16) al GND común de la FPGA.
5. Alimentar el panel con su fuente de 5 V.

## 4. Pendientes

- **Fila D (pin 12 del panel):** el documento del Grupo 4 (`grupo4-pantalla/docs/06-pinout-fotografiado.md`) indica que la etiqueta es `NC` y no `D`. Confirmar la fila D con multímetro antes de cablear.
- **Prueba del Grupo 4:** `PRUEBA_2` se verificó con los pines actuales. Los cuatro cambios exigen repetir la prueba en placa.
- **Validador:** la regla de pines fijos de la pantalla en `validar_pines.py` refleja los pines actuales. Hay que actualizarla cuando se cambie `top.cst`.

## 5. Verificación del cargue (después de reubicar)

1. Validar pines: `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`.
2. Con el bitstream cargado y el panel encendido, debe verse el cuadro de prueba del Grupo 4 (`PRUEBA_2`).
3. Si el panel muestra líneas o filas desplazadas, revisar primero `hub_addr` (orden A a E), luego `hub_clk` y `hub_lat`.
