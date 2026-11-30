# Prueba de la consola FPGA con teclado del PC

**Montaje independiente de prueba para la Tang Nano 9K (27 MHz).** No sustituye el SoC final ni modifica el repositorio de los grupos. El procesador FemtoRV32 ejecuta el motor C de PAC-MAN y Snake del Grupo 5; el computador únicamente publica estados de teclas por el puente USB-UART integrado de la tarjeta. El panel recibe sus señales del RTL MMIO del Grupo 4, exactamente como está en `grupo4-pantalla_v7.zip`.

## 1. Arquitectura

```mermaid
flowchart LR
    PC[Teclado PC / Python] -->|USB-UART 115200 8N1| K[Periférico teclado]
    K -->|MMIO: lectura| CPU[FemtoRV32 / programa C G5]
    RAM[RAM programa/datos 32 KiB] <--> CPU
    CPU -->|MMIO: píxeles y START| FB[Periférico HUB75E G4]
    FB -->|RGB, A-E, CLK, LAT, OE| PANEL[Panel LED 64x64]
    FB -->|STATUS| CPU
```

No se envían imágenes, instrucciones del juego ni código máquina por el teclado. La UART es sólo entrada. No hay salida de vídeo en la ventana de Python: el juego se ve en el panel. Sin audio, joystick físico, EEPROM ni Flash externa. Los récords son de sesión.

## 2. Importar las fuentes auténticas (obligatorio)

El ZIP incluye el RTL G4, el SoC de prueba, el adaptador C, el receptor UART, el teclado Python, el Makefile, las restricciones y los testbenches. El CPU y el motor G5 se importan del clon existente, sin alterarlo ni usar código sustituto. Se verifican los hashes Git de los 11 archivos de la revisión del árbol `7917bf23f73d88cfb5d7248dfcc02ce415c59cb6` consultada el 26 de noviembre de 2026. El motor C se toma de `grupo5-juego-menu/firmware/`; el CPU de `grupo3-audio/Implementacion/soc_Peri_Audio/rtl/cpu/femtorv32_quark.v`.

```bash
REPO="$HOME/Documentos/FelipeLinux/NACHOLinux/7_Semestre_linux/Digital/Proyecto-Final-Digital-Grupo-10"
git -C "$REPO" fetch origin
make fuentes REPO="$REPO"
```

El importador utiliza los identificadores de objeto Git exactos, no el contenido mutable del directorio de trabajo. Si un objeto no está disponible localmente, detiene la importación y lo indica. No crea commits ni modifica archivos del clon.

## 3. Herramientas y simulación

Usa el entorno OSS CAD Suite del curso previamente activado. Se requieren `riscv64-unknown-elf-gcc` (RV32I/ILP32 con libgcc), `objcopy` de la misma cadena, Python 3, Icarus Verilog, Yosys, nextpnr-himbaechel, gowin_pack, openFPGALoader. Si tu compilador tiene prefijo diferente, por ejemplo `riscv32-unknown-elf-`, pasa `CROSS=riscv32-unknown-elf-` a make.

```bash
make sim-teclado
make firmware
make sim
```

`sim-teclado` verifica recepción UART, dos jugadores, pulsaciones breves y watchdog. `sim` compila y ejecuta el motor G5 en el FemtoRV32 simulado: comprueba las 4096 escrituras alineadas de cada cuadro, START, fin de intercambio de banco y respuesta de la imagen del menú al recibir la tecla abajo. Reduce T_BASE y la duración de bit UART únicamente en el RTL de prueba; el firmware conserva el periodo objetivo de 150 ms. Puede tardar debido a la simulación de millones de ciclos; el testbench tiene timeout. Estos resultados no se han ejecutado en el entorno de preparación: deben obtenerse en tu máquina.

## 4. Sintetizar y cargar en SRAM

```bash
make syn
make stats
# Sólo si la síntesis y el enrutamiento terminan correctamente:
make config
```

La RAM del CPU es de 32 KiB. El linker comprueba que programa y datos caben con al menos 2 KiB reservados para pila. El framebuffer físico G4 usa dos DPB según la síntesis aislada anterior; el SoC completo debe sintetizarse para confirmar recursos, inferencia de RAM y 27 MHz. No se permite ignorar un fallo de timing. El bitstream se genera localmente en `build/top.fs` y se carga de forma volátil (`-m`); no se escribe Flash. No se incluye un bitstream precompilado.

## 5. Conexión del panel

Se conserva la asignación de pines del prototipo de video G4 (la entrada S1 de reset usa LVCMOS18 como el CST del SoC del grupo 3, en vez de LVCMOS33). Compara con tu montaje probado y el esquema de la placa antes de conectar. UART: RX FPGA pin 18, puente USB de la placa, sin TX. Reloj pin 52 y botón S1 pin 4; no conectes el teclado a GPIO.

| Señal | Pin FPGA |
|---|---:|
| R1/G1/B1 | 25 / 26 / 27 |
| R2/G2/B2 | 28 / 29 / 30 |
| A/B/C/D/E | 33 / 34 / 40 / 35 / 41 |
| CLK/LAT/OE | 42 / 51 / 53 |

Usa el mismo conexionado HUB75E validado previamente por el equipo. La discrepancia de serigrafía NC/D continúa pendiente; no improvisar cableado. Alimenta el panel mediante su fuente externa apropiada, une GND, verifica niveles lógicos y usa adaptación de niveles si la requiere. No alimentes la matriz desde GPIO ni desde el USB de la FPGA. Realiza el conexionado sin energía. Mantén el panel apagado al programar hasta verificar conexiones. S1 reinicia CPU y periféricos; la salida OE permanece inhibida hasta publicar el primer cuadro.

## 6. Jugar desde Linux Mint

Identifica el puerto UART (no el JTAG):

```bash
ls /dev/ttyUSB* /dev/ttyACM* 2>/dev/null
make teclado PORT=/dev/ttyUSB1
```

Si no es `/dev/ttyUSB1`, reemplázalo por el puerto correcto. Cierra picocom/minicom u otros programas que usen el puerto. Si aparece `ModuleNotFoundError: tkinter`, instala `python3-tk` con `sudo apt install python3-tk` (en el Python del sistema). Si hay falta de permisos revisa pertenencia al grupo `dialout` y vuelve a iniciar sesión tras añadirlo. No requiere pyserial ni paquetes pip. Puedes abrir la GUI con `/usr/bin/python3 teclado.py --port /dev/ttyUSB1` si tu entorno usa otro Python.

La ventana debe tener foco. Las teclas se envían al presionar, soltar y cada 20 ms. Al perder foco se envía estado neutro; si deja de llegar comunicación por 500 ms se neutraliza en hardware.

| Control | Acción |
|---|---|
| WASD o flechas | Dirección J1 |
| IJKL | Dirección J2 |
| Enter | J1: iniciar, pausar/reanudar o repetir tras el resultado |
| Espacio | J2: reiniciar durante la partida |
| Esc | Ambos botones: volver al menú desde la partida/resultado |
| Menú: arriba/abajo | PAC-MAN / Snake |
| Menú: izquierda/derecha | 1 / 2 jugadores |

Los movimientos y botones se traducen al `JoystickInput` de G5; la lógica del juego conserva sus reglas. Las pulsaciones breves se retienen hasta la siguiente lectura del procesador. Para cambios de dirección fiables, mantén la tecla hasta el próximo paso de lógica.

## 7. Contrato MMIO del montaje de prueba

| Dirección | Acceso | Contenido |
|---|---|---|
| `0x00000000`–`0x00007FFF` | R/W | RAM de programa, datos y pila |
| `0x00400000` | R | Teclado: bits 4:0 J1, 9:5 J2; lee y consume pulsaciones pendientes |
| `0x00400004` | R | Contador de ciclos de 32 bits; temporizador de software |
| `0x00480000`–`0x00483FFC` | W | Un píxel RGB111 en bits 2:0 por palabra alineada |
| `0x004C0000` | R/W | CONTROL G4: bit0 DISPLAY_EN, bit1 START |
| `0x004C0004` | R | STATUS G4: bit0 DISPLAY_EN, bit1 BUSY, bit2 DONE, bit3 FRONT_VALID |
| `0x004C0008` | R | FRAMES G4 |

El periférico de teclado temporal ocupa la región UART; no es el contrato UART definitivo de G6. Las direcciones restantes de este montaje no seleccionan RAM. El decodificador global distingue RAM, teclado, framebuffer y control. La respuesta de lectura se selecciona usando la etiqueta registrada en el mismo flanco que los datos síncronos. El framebuffer acepta escrituras sólo cuando `mem_wmask=1111`, se selecciona su región y BUSY está en cero. El software llena los 4096 píxeles del banco posterior, escribe CONTROL=3, espera DONE=1/BUSY=0. La FSM refresca el panel sin intervención del procesador.

## 8. Estado de validación

- Los cinco RTL G4 incluidos son idénticos byte a byte a v7.
- Se comprobaron la sintaxis Python y ejemplos del protocolo de teclas.
- Se compiló y enlazó el adaptador nuevo como RV32I, con un motor de prueba mínimo y la misma interfaz; se verificó la imagen de RAM de 8192 palabras. Esto NO prueba el juego real.
- Este entorno no dispone de Icarus, Yosys ni nextpnr, y no puede descargar el repositorio por Git. La simulación con el CPU y motor exactos, la compilación real con GCC/libgcc, síntesis, timing y prueba física deben completarse localmente. El paquete es un montaje de prueba, no una versión certificada ni un reemplazo del SoC de G6.
