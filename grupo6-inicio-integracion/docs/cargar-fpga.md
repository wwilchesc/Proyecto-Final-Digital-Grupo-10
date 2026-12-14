# Guía: cargar la consola en la Tang Nano 9K desde cero

Para: integrantes del grupo 6 que van a cargar el código en la placa.

Esta guía sigue el orden real que usamos. Si algo no coincide, el orden de los pasos 1 a 4 sigue siendo el correcto.

## 0. Requisitos

- WSL con Ubuntu. El usuario de WSL es `pablo` y la suite de herramientas está en:
  `/home/pablo/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/bin`
  Esa carpeta trae `yosys`, `nextpnr-himbaechel`, `gowin_pack`, `iverilog`, `vvp` y `openFPGALoader`.
- `riscv64-unknown-elf-gcc` instalado en WSL (para el firmware).
- `usbipd` instalado en Windows.
- Placa Tang Nano 9K conectada por USB.

En WSL, el repositorio está en `/mnt/c/Users/Usuario/Desktop/Digital 1/Proyecto-Final-Digital-Grupo-10`. Los espacios en la ruta rompen los comandos si no van entre comillas.

## 1. Revisar pines

Desde Windows, en la raíz del repositorio:

```
python .claude/skills/validar-cargue-fpga/scripts/validar_pines.py
```

Debe terminar con `0 error(es)`. Los avisos (15 actualmente) son esperados: las redes de la LCD integrada, la tarjeta TF y el puente UART. Revisa que la LCD y la tarjeta TF estén desconectadas.

## 2. Compilar firmware, simular y sintetizar

Todo esto se hace dentro de WSL, en `grupo6-inicio-integracion/soc/`. Con la suite cargada en el `PATH`:

```
make firmware          # compila el firmware y genera firmware.hex (8192 palabras)
make sim-eeprom        # simulación de la EEPROM: debe decir PASS
make sim CICLOS=2000000  # simulación del juego: debe decir PASS
make -B syn            # síntesis, place & route y build/top.fs (desde cero)
```

`make -B` fuerza la reconstrucción completa. Sin `-B`, make puede decir "Nothing to be done" aunque el bitstream sea viejo.

Revisa que `build/top.fs` tenga la fecha de hoy.

## 3. Conectar la placa a WSL

La placa no aparece en WSL por defecto. Desde PowerShell en Windows:

```
usbipd list
usbipd attach --wsl --busid <BUSID>
```

El `BUSID` de la placa es el que tiene `0403:6010` (en nuestro equipo, `2-1`). El estado debe pasar de `Shared` a `Attached`.

Importante: la placa vuelve a `Shared` después de cada sesión de carga. Antes de cada cargue hay que ejecutar `usbipd attach` de nuevo y esperar unos segundos.

## 4. Cargar el bitstream

Desde WSL, en `grupo6-inicio-integracion/soc/`:

```
openFPGALoader --detect                    # debe mostrar idcode 0x100481b, GW1N-9C
openFPGALoader -b tangnano9k -m build/top.fs
```

El final correcto es `CRC check: Success` y código de salida 0. Si aparece `device not found`, vuelve al paso 3.

## 5. Revisar la placa

Orden recomendado (una cosa a la vez):

1. Botones y LEDs.
2. UART.
3. Pantalla HUB75.
4. Joystick.
5. EEPROM (requiere la 24LC256 cableada en los pines 31 y 32, con pull-ups de 4,7 kΩ).
6. Audio.

Si una parte falla, prueba solo esa antes de seguir con la siguiente.

## Problemas conocidos

- **Pantalla con brillo muy bajo:** revisar la fuente de 5 V del panel y el adaptador de nivel 3,3 V → 5 V (ver `conexion-fpga/01-pantalla-hub75.md`).
- **EEPROM:** los pines 31 y 32 son los mismos de la LCD integrada. No conectar esa LCD al mismo tiempo.
- **Periféricos sin conectar:** el firmware sigue funcionando sin EEPROM; los récords simplemente no se guardan.
