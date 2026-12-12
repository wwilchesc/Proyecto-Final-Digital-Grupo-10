# Diagramas del controlador HUB75E — G4

Diseño vigente: RGB111, 3 bits por píxel, ocho colores, un plano, doble banco de fotogramas. Las seis líneas RGB transmiten dos píxeles de la misma columna. La lógica de filas sigue activa.

| Diagrama | Alcance |
|---|---|
| [Caja negra RGB111](1.Arquitectura/caja-negra-rgb111.svg) ([fuente DOT](1.Arquitectura/caja-negra-rgb111.dot)) | Puertos reales del periférico, offset de 16 bits y salidas HUB75E |
| [Bloques RGB111](1.Arquitectura/bloques-rgb111.svg) ([fuente DOT](1.Arquitectura/bloques-rgb111.dot)) | Arquitectura MMIO de doble banco; véase tabla de anchos del README principal |
| [FSM RGB111](../../DiagramaFSM.png) | Diez estados y fin de barrido |
| [ASMD RGB111](6.ASMD/06.asmd-rgb111.md) | Transferencias activas, sin recorrido de planos |
| [Tabla de transferencias](../07-tabla-transferencias-rgb111.md) | T1–T12 y T14 |
| [Tiempos RGB111](3.Tiempos/README-rgb111.md) | Barrido y cambio de banco; T_BASE real y de simulación |
| [MMIO editable](7.MMIO/Integracion_MMIO_HUB75E_diagramas.drawio) | Adaptador, memoria, handshake y señales |
| [Flujo RGB111](2.Barrido/flujo-rgb111.svg) ([fuente DOT](2.Barrido/flujo-rgb111.dot)) | Algoritmo de barrido de un único plano |
| [Decodificador RGB111](4.Decodificador_local/decodificador-rgb111.svg) ([fuente DOT](4.Decodificador_local/decodificador-rgb111.dot)) | Validación de accesos y selección de registros MMIO |

## Antecedentes del diseño

Los siguientes archivos se conservan como documentación histórica; no definen la interfaz actual.

- [Caja negra original](1.Arquitectura/DiagramaCajaNegra.drawio.png) (offset de 5 bits del diseño inicial, no de la interfaz superior actual).
- [Bloques originales de G4](../../DiagramadeBloquesG4.png) (conservados; la versión RGB111 explicita la adaptación de 3 a 24 bits).
- [Caja negra inicial](1.Arquitectura/Diagrama_cajanegra.png).
- [Flujo del prototipo](2.Barrido/Diagrama_Flujo_HUB75_64x64.pdf).
- [Tiempos originales](3.Tiempos/DiagramaTiempos.png).
- [Decodificador local inicial](4.Decodificador_local/Decodificador_local.drawio) y [ejemplos](4.Decodificador_local/ejemplos/decodificador_local_facil.drawio).
- [Diseño preliminar](5.Preliminar/hub75e-diseno-preliminar.drawio).
- [ASMD parametrizable del prototipo](6.ASMD/asmd-rtl-hub75.drawio) y [tabla histórica](../07-tabla-transferencias-hub75.md).

[Contrato MMIO de G4](../../integracion_mmio/README.md). No se presenta este conjunto de diagramas como descripción de la implementación G6 de un solo framebuffer.
