# 04 · Audio I2S (amplificador MAX98357A)

**Dueño del RTL:** Grupo 3 (`grupo3-audio/Implementacion/soc_Peri_Audio/rtl/perip_audio.v` y `perip_i2s_core.v`).
**Estado de pines:** propuestos. **BCLK cambia de 35 a 38**, porque el 35 es la fila D de la pantalla, que no se mueve.
**Dirección en el bus:** `0x0047_0000`.

## 1. Tabla de pines

| Señal en el top | Pin FPGA (propuesto) | Señal I2S | Pin del MAX98357A | Nota |
|---|---|---|---|---|
| `bclk` | **38** (antes 35) | BCLK | BCLK | Pin 38 es el lector de tarjeta TF de la placa |
| `lrck` | 36 | LRCK / LRC | LRC | Pin 36 es la red TF_SCLK |
| `sdin` | 37 | SDIN | DIN | Pin 37 es la red TF_MOSI |

Los pines 36 a 38 son del lector de tarjeta TF de la placa: válidos mientras no se inserte una tarjeta TF.

## 2. Diagrama de conexión

```mermaid
flowchart LR
    subgraph FPGA["Tang Nano 9K"]
        B["pin 38 · bclk"]
        L["pin 36 · lrck"]
        D["pin 37 · sdin"]
    end
    subgraph AMP["MAX98357A"]
        A["BCLK · LRC · DIN<br/>VIN · GND<br/>OUT+ · OUT−"]
    end
    SP["Parlante 8 Ω"]
    B --> A
    L --> A
    D --> A
    A --> SP
    V["Alimentación VIN"] --> A
    GND["GND común"] --- FPGA
    GND --- AMP
```

## 3. Pasos de cableado

1. Conectar BCLK, LRC y DIN a los pines 38, 36 y 37.
2. Conectar el parlante de 8 Ω a OUT+ y OUT−.
3. Alimentar VIN y conectar GND al GND común.
4. Revisar en el datasheet del MAX98357A los pines de modo de apagado (SD) y de ganancia (GAIN) y dejarlos en el valor que indique el grupo 3.

## 4. Verificación antes de energizar

1. Continuidad de BCLK, LRC y DIN hasta el pin del amplificador.
2. Parlante sin cortocircuito con GND o VIN.
3. Medir VIN antes de conectar el amplificador.

## 5. Consideración de nivel lógico

El MAX98357A se puede alimentar entre 2,5 V y 5,5 V. Con VIN de 5 V, su umbral de nivel alto es de unos 3,5 V, y las señales de 3,3 V de la FPGA pueden no alcanzarlo de forma fiable. **Verificar con el Grupo 3 y el datasheet** si conviene alimentar a 3,3 V.

## 6. Verificación del cargue

1. Validar pines: `python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py`.
2. Con el SoC cargado y la melodía en marcha, el parlante debe sonar.
3. Si no suena: medir BCLK con el osciloscopio. Debe ser un tren de pulsos estable a la frecuencia del I2S del Grupo 3.
4. Si suena distorsionado o con ruido, revisar primero la alimentación y el nivel lógico (sección 5).
