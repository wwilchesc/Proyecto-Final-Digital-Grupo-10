# G4 — Controlador de pantalla RGB111 de 64 × 64 (HUB75E)

Proyecto final de Electrónica Digital 1 — Universidad Nacional de Colombia. FPGA Tang Nano 9K y procesador FemtoRV32.

## Integrantes

- Gisela Barrera Florez
- Sandra Amaya Betancourt
- Erika Briyith Hueso Castro
- Sebastian Cespedes
- Juan Jose Mora
- Luis Felipe Cardenas

## Arquitectura implementada por G4

El periférico `perip_hub75` recibe píxeles mediante MMIO, conserva dos fotogramas completos y refresca el panel de manera autónoma. El formato es RGB111: tres bits `{R,G,B}` por píxel, ocho colores (incluido negro) y un único plano de color. Los seis bits RGB del conector corresponden a dos píxeles de la misma columna, uno de la fila `row` y otro de `row+32`.

| Característica | Valor |
|---|---|
| Reloj nominal | 27 MHz |
| Resolución | 64 × 64 |
| Barrido | 32 parejas de filas, 64 columnas por pareja |
| Color | RGB111, `PLANES=1`, `PW=1` |
| Memoria útil | 12 288 bits por fotograma; 24 576 bits para dos bancos |
| Tiempo de iluminación del núcleo | `T_BASE+1` ciclos, `T_BASE=1024` por defecto |

![Caja negra RGB111](docs/diagramas/1.Arquitectura/caja-negra-rgb111.svg)

![Bloques del periférico RGB111](docs/diagramas/1.Arquitectura/bloques-rgb111.svg)

Las figuras representan el diseño G4. El bus dispone de dos selecciones independientes y un offset de 16 bits. Los dos datos de 3 bits de la RAM se expanden combinacionalmente a los puertos heredados de 24 bits del datapath; no se almacenan 24 bits por píxel. `plane` permanece en cero tras reset.

| Conexión | Señales y anchos |
|---|---|
| SoC → adaptador | `clk`, `rst`, `cs_fb`, `cs_ctrl`, `rd`, `wr` (1 bit c/u), `addr[15:0]`, `d_in[31:0]` |
| Adaptador → SoC | `d_out[31:0]`, lectura registrada |
| Adaptador → RAM | `we` (1), `waddr[11:0]`, `wdata[2:0]` |
| Datapath → RAM | `fb_addr_top[11:0]`, `fb_addr_bot[11:0]` |
| RAM → adaptador → datapath | `pix_top[2:0]`, `pix_bot[2:0]` → dos palabras expandidas de 24 bits |
| FSM → datapath | `load_rgb`, `inc_col`, `clr_col`, `inc_row`, `clr_row`, `load_addr`, `clr_timer`, `inc_timer` (1 bit c/u); `inc_plane` y `clr_plane` heredadas, sin recorrido de planos |
| Datapath → FSM | `col_last`, `row_last`, `plane_last`, `timer_done` (1 bit c/u); `plane_last=1` en RGB111 |
| FSM → control MMIO | `frame_done`, `hub_oe_core` (1 bit c/u) |
| Control MMIO → RAM | `disp_bank` (1 bit); escritura al banco complementario |
| Salidas al panel | `r1,g1,b1,r2,g2,b2` (3+3 bits), `hub_addr[4:0]`, `hub_clk`, `hub_lat`, `hub_oe` (1 bit c/u) |

## Barrido y publicación de imágenes

La FSM de diez estados lee la pareja de píxeles, prepara RGB, genera un pulso CLK por columna y repite 64 veces. Después pulsa LAT, carga la dirección de fila, habilita OE en bajo y espera el temporizador. Avanza a la siguiente pareja; al finalizar la pareja 31 genera `frame_done` y reinicia las coordenadas. No hay recorrido de múltiples planos ni tiempos ponderados en G4.

![FSM RGB111](DiagramaFSM.png)

| Región o registro | Dirección | Función |
|---|---|---|
| Framebuffer | `0x00480000`–`0x00483FFC` | Una escritura de palabra por píxel; bits útiles `[2:0]` |
| CONTROL | `0x004C0000` | bit 0 DISPLAY_EN; bit 1 START |
| STATUS | `0x004C0004` | DISPLAY_EN, BUSY, DONE, FRONT_VALID en bits 0–3 |
| FRAMES | `0x004C0008` | Número de barridos completos |

El procesador escribe los 4096 píxeles del banco posterior mientras BUSY=0, solicita START y espera DONE=1/BUSY=0. El controlador intercambia los bancos en el flanco que finaliza el barrido si BUSY ya estaba activo. No se copia la RAM. FRONT_VALID inhibe la salida hasta el primer intercambio.

## Módulos RTL y señales físicas

| Módulo | Responsabilidad |
|---|---|
| [`perip_hub75.v`](integracion_mmio/rtl/perip_hub75.v) | Integración, validación de accesos y adaptación RGB111 a los puertos heredados |
| [`perip_hub75_ctrl.v`](integracion_mmio/rtl/perip_hub75_ctrl.v) | Decodificación local, registros MMIO y cambio de banco |
| [`framebuffer_rgb111.v`](integracion_mmio/rtl/framebuffer_rgb111.v) | RAM superior e inferior; cada RAM almacena 2048 píxeles de cada banco |
| [`hub75_control.v`](integracion_mmio/rtl/hub75_control.v) | FSM de diez estados; CLK, LAT, OE del núcleo y órdenes al datapath |
| [`hub75_datapath.v`](integracion_mmio/rtl/hub75_datapath.v) | Registros, contadores, direcciones, comparadores y seis salidas RGB |

| Señal física prevista | Ancho | Función |
|---|---:|---|
| RGB1 y RGB2 | 3 + 3 | Dos píxeles de una columna, de las filas row y row+32 |
| hub_addr | 5 | Dirección de la pareja de filas |
| hub_clk | 1 | Desplazamiento de una columna; no es el reloj principal de la FPGA |
| hub_lat | 1 | Captura de los datos desplazados |
| hub_oe | 1 | Habilitación activa en bajo; puede ser bloqueada por el control MMIO |

El panel requiere alimentación externa adecuada y masa común con la FPGA. El pinout, los niveles eléctricos y el direccionamiento físico de filas requieren verificación independiente de la simulación RTL.

## Diagramas de funcionamiento

[Flujo RGB111](docs/diagramas/2.Barrido/flujo-rgb111.svg) · [Decodificador MMIO](docs/diagramas/4.Decodificador_local/decodificador-rgb111.svg) · [Integración MMIO editable](docs/diagramas/7.MMIO/Integracion_MMIO_HUB75E_diagramas.drawio).

![Temporización lógica con T_BASE=8; no es una captura física](DiagramaTiempos.png)

## Documentación y validación

- [Índice de documentación](docs/README.md), [identificación del panel](docs/01-identificacion-panel.md) e [interfaz con la Tang Nano 9K](docs/02-interfaz-hub75e-y-tang-nano9k.md).
- [Riesgos y pruebas](docs/03-riesgos-y-pruebas.md), [plan y trazabilidad](docs/04-plan-y-trazabilidad.md) y [declaración de uso de IA](docs/05-declaracion-uso-ia.md).
- [Fotografías y evidencias](docs/fotos/README.md).
- [Contrato MMIO y código definitivo G4](integracion_mmio/README.md).
- [Explicaciones de los módulos](integracion_mmio/explicacion/README.md).
- [Índice de diagramas](docs/diagramas/README.md).
- [ASMD RGB111](docs/diagramas/6.ASMD/06.asmd-rgb111.md) y [tabla de transferencias](docs/07-tabla-transferencias-rgb111.md).
- [Temporización RGB111 y handshake](docs/diagramas/3.Tiempos/README-rgb111.md).
- [Identificación y conexión del panel](docs/06-pinout-fotografiado.md); queda por confirmar eléctricamente el contacto serigrafiado NC/D.
- [Prototipos anteriores](Prueba_de_funcionamiento/), video UART (rama de respaldo G4) y SoC experimental G4 (rama de respaldo G4): antecedentes, no la fuente del periférico definitivo.

La simulación del periférico se reproduce con `cd integracion_mmio && make sim`. El informe E6 registró PASS del periférico y del SoC experimental con CPU. La síntesis aislada de G4 reportó dos DPB; el cierre temporal del SoC definitivo debe comprobarse por separado.

## Distinción respecto de G6

Esta documentación describe el RTL de G4, no el bitstream de la consola integrada. G6 contiene un framebuffer único con escrituras directas de `present()` y no implementa el intercambio START/BUSY/DONE de G4. La configuración de barrido del bitstream de demostración se debe identificar antes de modificar G6.

## Historial del desarrollo

Las pruebas intermedias y los diagramas sustituidos se conservan en la rama `respaldo/g4-entregable`. Esta carpeta presenta el entregable RGB111 de G4. El resultado PASS corresponde a simulación del periférico, no a validación física de G6.
