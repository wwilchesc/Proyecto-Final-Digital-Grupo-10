# 03 · EEPROM 24LC256 en protoboard (I2C)

**Dueño del RTL:** Grupo 1 (`grupo1-memoria-externa/integracion/rtl/perip_i2c.v`).
**Estado de pines:** propuestos (pendientes de aprobación). Son los que definió el Grupo 1 y no chocan con la pantalla.
**Dirección en el bus:** `0x0046_0000`. La EEPROM responde en la dirección I2C `0x50`.
**Lo que no se usa:** la flash SPI de la placa (pines 59 a 62). Es la flash de configuración de la FPGA.

## 1. Tabla de pines

| Señal en el top | Pin FPGA | Señal I2C | Nota |
|---|---|---|---|
| `i2c_scl` | 31 | SCL | Drenador abierto. Pull-up de 4,7 kΩ a 3,3 V |
| `i2c_sda` | 32 | SDA | Drenador abierto. Pull-up de 4,7 kΩ a 3,3 V |

Conexiones del 24LC256 (encapsulado DIP-8 o SOIC-8, pin 1 marcado):

| Pin 24LC256 | Nombre | Conexión |
|---|---|---|
| 1 | A0 | GND (dirección 0x50) |
| 2 | A1 | GND |
| 3 | A2 | GND |
| 4 | VSS | GND |
| 5 | SDA | Línea SDA (pin 32 de la FPGA), con pull-up |
| 6 | SCL | Línea SCL (pin 31 de la FPGA), con pull-up |
| 7 | WP | GND para escribir; 3,3 V para proteger |
| 8 | VCC | 3,3 V, con 100 nF a GND |

## 2. Diagrama de conexión

```mermaid
flowchart LR
    subgraph FPGA["Tang Nano 9K (3,3 V)"]
        SCL["pin 31 · i2c_scl"]
        SDA["pin 32 · i2c_sda"]
    end
    subgraph PB["Protoboard"]
        R1["4,7 kΩ"]
        R2["4,7 kΩ"]
        E["24LC256<br/>A0 A1 A2 = GND<br/>WP = GND"]
    end
    V["3,3 V"] --> R1
    V --> R2
    V --> E
    SCL --- R1
    SCL --- E
    SDA --- R2
    SDA --- E
    GND["GND común"] --- E
    GND --- FPGA
```

## 3. Pasos de cableado

1. Colocar el 24LC256 en la protoboard con su muesca hacia el mismo lado que el pin 1.
2. Conectar VCC y WP según la tabla. Poner 100 nF entre VCC y GND.
3. Conectar A0, A1, A2 y VSS a GND.
4. Conectar SCL y SDA con cables cortos a los pines 31 y 32.
5. Poner una resistencia de 4,7 kΩ de SCL a 3,3 V y otra de SDA a 3,3 V. Sin ellas el bus no sube a 1.
6. GND común con la FPGA.

## 4. Verificación antes de energizar

1. Continuidad de SCL y SDA hasta el pin del 24LC256.
2. Resistencia entre SCL y 3,3 V, y entre SDA y 3,3 V: cerca de 4,7 kΩ.
3. Ningún cortocircuito entre SCL y SDA.
4. Con energía y sin la FPGA cargada: SCL y SDA medidos a 3,3 V en reposo.

## 5. Verificación del cargue

1. Validar pines: `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`.
2. El firmware debe escribir `CLK_DIV = 67` al arrancar. Con el valor de reset (124) el bus va a unos 54 kHz.
3. Prueba del Grupo 1: escribir un byte en la dirección `0x0010`, leerlo y comparar. Con `STATUS.ACK_IN = 0` la EEPROM respondió.
4. Si `ACK_IN` queda en 1, revisar primero las direcciones A0 a A2 y WP.

## 6. Pendientes

- Confirmar que 31 y 32 salen a un pin del header. El esquemático los rotula `RGBINIT`, la red de inicialización de la LCD integrada: válido mientras la LCD esté desconectada.
- Verificar el formato de la tabla de récords (pendiente en el README del Grupo 1).
