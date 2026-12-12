# Tabla de transferencias — G4 RGB111

Basada en `integracion_mmio/rtl/hub75_control.v` y `hub75_datapath.v`. Diez estados, trece transferencias alcanzables después de reset. T13 se omite del recorrido porque `PLANES=1`; T14 conserva la orden `clr_plane` del RTL original. El pulso `frame_done` es combinacional, no una salida registrada.

| T | Estado actual | Condición | Órdenes | Cambio de salida / condición | Estado siguiente |
|---|---|---|---|---|---|
| T1 | S_READ | Siempre | — | — | S_WAIT |
| T2 | S_WAIT | Siempre | load_rgb | — | S_BITS |
| T3 | S_BITS | Siempre | — | CLK←1 | S_CLK1 |
| T4 | S_CLK1 | Siempre | — | CLK←0 | S_CLK0 |
| T5 | S_CLK0 | !col_last | inc_col | — | S_READ |
| T6 | S_CLK0 | col_last | — | OE_core←1, LAT←1 | S_LAT1 |
| T7 | S_LAT1 | Siempre | clr_col | LAT←0 | S_LAT0 |
| T8 | S_LAT0 | Siempre | load_addr | — | S_ADDR |
| T9 | S_ADDR | Siempre | clr_timer | OE_core←0 | S_SHOW |
| T10 | S_SHOW | !timer_done | inc_timer | — | S_SHOW |
| T11 | S_SHOW | timer_done | — | OE_core←1 | S_BLANK |
| T12 | S_BLANK | !row_last | inc_row, clr_col | — | S_READ |
| T14 | S_BLANK | row_last | clr_plane, clr_row, clr_col | frame_done=1 durante el estado | S_READ |

## Registros y comparadores

| Registro | Ancho | Función |
|---|---:|---|
| col | 6 | 0–63 |
| row | 5 | 0–31 |
| plane | 1 | Siempre 0 tras reset |
| timer | 16 | 0 a T_BASE |
| hub_addr | 5 | Copia registrada de row |
| RGB | 6 | Dos píxeles RGB111, 3 bits cada uno |

`col_last=(col==63)`, `row_last=(row==31)`, `plane_last=1` en el recorrido válido, `timer_done=(timer==T_BASE)`. Reset síncrono: estado S_READ, contadores, RGB y dirección a cero, CLK/LAT a cero y OE_core a uno. T14 genera `frame_done` por la condición del estado y los comparadores, no por una orden de escritura MMIO.

[ASMD](diagramas/6.ASMD/06.asmd-rgb111.md) · [Temporización](diagramas/3.Tiempos/README-rgb111.md).
