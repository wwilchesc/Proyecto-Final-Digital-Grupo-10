# Temporización del barrido y del intercambio — G4

![Última columna y cambio de banco](../../../DiagramaTiempos.png)

La figura de la raíz representa **T_BASE=8**, última columna y pareja 31, con una solicitud de intercambio ya pendiente. Es un ejemplo lógico abreviado, no la temporización nominal de la placa ni una captura medida. RGB[5:0] equivale a `{R1,G1,B1,R2,G2,B2}`, dos píxeles de 3 bits cada uno. No existen tiempos ponderados por plano en G4.

| Flanco relativo | Estado después del flanco | Evento |
|---:|---|---|
| 0 | S_READ | Última columna, direcciones presentes |
| 1 | S_WAIT | RAM registra dos píxeles |
| 2 | S_BITS | RGB registrado |
| 3 | S_CLK1 | CLK sube |
| 4 | S_CLK0 | CLK baja |
| 5 | S_LAT1 | LAT sube, OE_core alto |
| 6 | S_LAT0 | LAT baja, columna se reinicia |
| 7 | S_ADDR | Dirección de fila registrada |
| 8 | S_SHOW | OE_core baja, timer=0 |
| 8+T_BASE | S_SHOW | timer=T_BASE, timer_done=1 |
| 9+T_BASE | S_BLANK | OE_core sube; frame_done=1 si row=31 |
| 10+T_BASE | S_READ | Reinicio de coordenadas si row=31; swap si BUSY ya estaba activo |

Con T_BASE=1024 por defecto y clk=27 MHz: intervalo visible de 1025 ciclos ≈ 37,96 µs. Una pareja requiere 64×5+3+1025+1=1349 ciclos; 32 parejas requieren 43 168 ciclos ≈ 1,599 ms (625,46 barridos/s nominales del núcleo, sin medición física). OE del panel puede permanecer alto por reset, DISPLAY_EN=0 o FRONT_VALID=0.

El testbench fija T_BASE=8 y clk=100 MHz: la fase visible del núcleo dura 9 ciclos, 90 ns. La otra [figura histórica](DiagramaTiempos.png) también usa T_BASE=8, pero no muestra el intercambio. Para G4, el pulso frame_done no depende de START; DONE cambia únicamente al completar una solicitud pendiente. Véase el [diagrama MMIO](../7.MMIO/Integracion_MMIO_HUB75E_diagramas.drawio).
