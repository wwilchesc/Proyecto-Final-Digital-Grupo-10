# 02 · Joysticks KY-023 con ADC MCP3008

**Dueño del RTL:** Grupo 2 (`grupo2-joystick/Codigo/rtl/perip_joystick.v`). Es la versión que se integra. La copia de `fragmentos/` tiene los mismos puertos y la misma lógica; solo cambian comentarios.
**Estado de pines:** asignados por el Grupo 2 en `grupo2-joystick/Codigo/rtl/README.md` (líneas 225 a 247).
**Integración en el SoC:** hecha en `grupo6-inicio-integracion/soc/` (`SOC.v`, `top.v`, `top.cst`, `Makefile` y `sim/SOC_tb_juego.v`). El módulo se copió sin cambios desde `grupo2-joystick/Codigo/rtl/perip_joystick.v` a `grupo6-inicio-integracion/rtl/`. **Pendiente:** simulación (`make sim`, requiere `iverilog`) y callbacks de lectura en el firmware.
**Dirección en el bus:** `0x0043_0000` (`cs[3]`).

## 1. Tabla de pines

| Señal en el top | Pin FPGA (Grupo 2) | Señal MCP3008 | Dirección FPGA | Nivel |
|---|---|---|---|---|
| `mcp_cs_n` | 54 | CS/SHDN (pin 10) | salida | 3,3 V |
| `mcp_sck` | 55 | CLK (pin 13) | salida | 3,3 V |
| `mcp_mosi` | 56 | DIN (pin 11) | salida | 3,3 V |
| `mcp_miso` | 57 | DOUT (pin 12) | entrada | 3,3 V |
| `joy_sw_n[0]` | 48 | SW del joystick 1 (J1) | entrada, activo en bajo | 3,3 V, pull-up |
| `joy_sw_n[1]` | 49 | SW del joystick 2 (J2) | entrada, activo en bajo | 3,3 V, pull-up |

Conexiones del MCP3008 (DIP-16, pin 1 marcado):

| Pin MCP3008 | Conexión |
|---|---|
| 1 (CH0) | VRx del joystick 1 |
| 2 (CH1) | VRy del joystick 1 |
| 3 (CH2) | VRx del joystick 2 |
| 4 (CH3) | VRy del joystick 2 |
| 5 a 8 (CH4 a CH7) | GND (no dejar flotantes) |
| 9 (DGND) | GND |
| 14 (AGND) | GND |
| 15 (VREF) | 3,3 V |
| 16 (VDD) | 3,3 V, con 100 nF a GND |

## 2. Diagrama de conexión

```mermaid
flowchart LR
    subgraph FPGA["Tang Nano 9K"]
        SPI["mcp_cs_n · mcp_sck<br/>mcp_mosi · mcp_miso"]
        SW["joy_sw_n[0] · joy_sw_n[1]"]
    end
    subgraph ADC["MCP3008 (3,3 V)"]
        C["CH0..CH3<br/>CS CLK DIN DOUT"]
    end
    subgraph J["Joysticks KY-023 (3,3 V)"]
        J1["J1: VRx · VRy · SW"]
        J2["J2: VRx · VRy · SW"]
    end
    SPI <--> C
    J1 -- "VRx VRy" --> C
    J2 -- "VRx VRy" --> C
    J1 -- "SW" --> SW
    J2 -- "SW" --> SW
```

## 3. Pasos de cableado

1. Alimentar el MCP3008 y los dos KY-023 a **3,3 V**, no a 5 V. El MCP3008 no tolera más de VDD en sus entradas.
2. Poner 100 nF entre VDD y GND del MCP3008.
3. Conectar CH0 a CH3 como en la tabla. Conectar CH4 a CH7 a GND.
4. Conectar las cuatro señales SPI a los pines de la tabla.
5. Conectar SW de cada joystick a su pin. El pin de la FPGA tiene pull-up interno (`PULL_MODE=UP`).
6. GND común: FPGA, MCP3008 y joysticks.

## 4. Verificación antes de energizar

Sin energía, con multímetro:
1. Continuidad de cada señal entre el conector y el pin del MCP3008.
2. Ningún eje en cortocircuito con 3,3 V o 5 V.
3. Mismo nodo de GND en todo el montaje.

Con 3,3 V y sin la FPGA:
4. Joystick en reposo: VRx y VRy cerca de 1,65 V.
5. Eje a un extremo: la tensión se acerca a 0 V o a 3,3 V.

## 5. Verificación del cargue

1. Validar pines: `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`.
2. Con el SoC cargado, leer `J1_X` y `J1_Y` en reposo: cerca de 512. La zona muerta del motor es ±128.
3. Mover el eje: el valor debe llegar cerca de 0 o de 1023.
4. Si `J1_X` queda fijo en 0 o 1023, revisar `mcp_cs_n` y el reloj `mcp_sck` con el osciloscopio (1,35 MHz).

## 6. Pendientes

- Confirmar en la placa que 54 a 57, 48 y 49 salen a un pin del header (ver hoja 00).
- Los pines 54 a 57 son de la red RGB de la LCD integrada, y 48 y 49 de la red SPI de la misma LCD: válidos mientras la LCD esté desconectada.
