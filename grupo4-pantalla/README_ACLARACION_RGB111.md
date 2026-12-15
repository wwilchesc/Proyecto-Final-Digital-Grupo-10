# Aclaración sobre los últimos commits RGB111 — G4

El propósito de los últimos cambios documentales del módulo de pantalla es consolidar la descripción del periférico HUB75E RGB111 y hacerla coherente con el RTL existente. En particular, el commit [`be9b57e`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/be9b57e92999b41d69899fb0dc8be70c49673263), registrado por Luis Felipe Cardenas (`LFelipeCJ`), reúne actualizaciones de los diagramas, la tabla de transferencias y el README de G4. **Este commit no implica la autoría exclusiva de los diseños ni de los diagramas originales.**

## Procedencia de los documentos

Para la actualización RGB111 se reutilizaron documentos y diagramas previos de los compañeros, y se adaptaron o reconstruyeron representaciones a partir del RTL del periférico. Se reconoce el trabajo previo del equipo y se distingue la elaboración original de la actualización documental posterior.

| Artefacto o actividad | Contribución registrada | Evidencia en Git |
| --- | --- | --- |
| ASMD del prototipo HUB75 | Juan Jose Mora (`juanmoradn`): incorporación del ASMD y su explicación. | [`2af9608`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/2af960815b38cf698c95a255f9d754728f2b46bb) |
| Tabla de transferencias del prototipo | Juan Jose Mora: incorporación y actualización de la tabla original. | [`7e0581f`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/7e0581f616a59c548ca174c9fd476090d6a2e763), [`ccb97c5`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/ccb97c5185e492298c6baa7fb4eea4bc638d1f71) |
| Caja negra, flujo, tiempos, decodificador local y diseño preliminar | Juan Jose Mora: organización de la documentación histórica. | [`8f13833`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/8f13833c67428d3f78998572050eb2cb90d89aa6) |
| Documentación MMIO | Juan Jose Mora: actualización de la documentación. | [`d41083c`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/d41083cd3ad7751a41f182de46dc47dce2a5fb2a) |
| Diagramas FSM y tiempos RGB111 | Sebastian Cespedes (`SebastianCespedes12`): incorporación de `DiagramaFSM.png` y `DiagramaTiempos.png`. | [`7a3f7ad`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/7a3f7ad10051e2b838deddc7e362daf12972748b) |
| Vídeos explicativos de conexiones y archivos principales | Sandra Amaya Betancourt (`sandr4AB`): incorporación de las evidencias explicativas. | [`cd860b9`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/cd860b9bb5c8ad991e55966c4c72e6612cb99031), [`33c8810`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/33c8810b50a1cf586b2b55b54a726338f8ce1f03) |
| Documentación preliminar H2 | Luis Felipe Cardenas: incorporación de propuestas y diagramas con asistencia de IA. | [`b36f91d`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/b36f91d07d80f832c3e0aef6ae45515d79d52f2a) |
| Actualización documental RGB111 | Luis Felipe Cardenas: consolidación, adaptación y reconstrucción de diagramas y documentación con asistencia de IA. | [`be9b57e`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/commit/be9b57e92999b41d69899fb0dc8be70c49673263) |

Los créditos anteriores identifican contribuciones verificables en el historial, no necesariamente la totalidad de los autores intelectuales de cada artefacto. No constituyen una lista exhaustiva de aportes individuales. Quedan por precisar con el equipo la autoría original de las figuras, las colaboraciones no registradas y las contribuciones específicas de los demás integrantes, incluidas Gisela Barrera Florez y Erika Briyith Hueso Castro.

## Alcance de la actualización y uso de IA

- La caja negra, el diagrama de bloques, el flujo, el decodificador local y la documentación MMIO se actualizaron para reflejar la arquitectura RGB111 de G4.
- El ASMD y la tabla de transferencias RGB111 toman como antecedentes los documentos incorporados por Juan Jose Mora y se ajustan al RTL de un solo plano, conservando la numeración de las transferencias.
- Los diagramas de FSM y tiempos incorporados por Sebastian Cespedes se reconocen como aportes previos del compañero.
- Se utilizó ChatGPT como apoyo para interpretar el RTL, reconstruir diagramas, elaborar explicaciones y actualizar la documentación. Parte de este trabajo se realizó mediante ingeniería inversa; no corresponde a un proceso de diseño descendente ejecutado íntegramente antes de la codificación.

El aporte de Luis Felipe Cardenas en esta actualización es de adaptación, documentación y estudio del diseño existente. No se reclama la autoría exclusiva de la arquitectura, de los algoritmos, del RTL ni de los diagramas desarrollados por los compañeros. El uso de IA tampoco constituye por sí mismo evidencia de diseño original, verificación experimental o aprendizaje individual.

## Conservación de la trazabilidad

Se mantiene el historial de commits y la documentación anterior en la rama [`respaldo/g4-entregable`](https://github.com/wwilchesc/Proyecto-Final-Digital-Grupo-10/tree/respaldo/g4-entregable/grupo4-pantalla). Esta aclaración complementa los archivos técnicos de G4 y no modifica el RTL ni los resultados de pruebas. Tampoco certifica el funcionamiento físico de la integración G6.

Referencias internas: [índice de diagramas](docs/diagramas/README.md), [ASMD RGB111](docs/diagramas/6.ASMD/06.asmd-rgb111.md), [tabla de transferencias RGB111](docs/07-tabla-transferencias-rgb111.md) y [declaración de uso de IA](docs/05-declaracion-uso-ia.md).
