# Universo anticipatorio de variables — v4

Fecha: 2 de diciembre de 2026. Ejecución de datos: `SIM-20261201-v4`.

## Decisión cerrada

El ejercicio anticipatorio conserva como respuesta
`consumo_pct_requerimiento`: consumo simulado de lunes a domingo expresado como
porcentaje del requerimiento total. No se recalculó, transformó ni imputó la
respuesta.

El instante de corte se fija en **lunes 00:00**, antes de cualquier orden,
recepción, movimiento, avance o consumo de la semana objetivo. Una variable
entra al universo principal únicamente si puede estar disponible en ese
instante y no contiene directamente el resultado de la misma semana.

Esta decisión cambia el propósito respecto del ajuste contemporáneo anterior:
se evaluará capacidad anticipatoria simulada, no asociación al cierre de la
semana ni causalidad empresarial.

## Resultado de la revisión de las 47 variables

| Decisión | Cantidad | Tratamiento |
|---|---:|---|
| Candidatas principales existentes | 22 | Se encuentran en las copias analíticas y están disponibles antes del corte. |
| Transformación principal | 1 | `movimientos_no_recepcion_previos = movimientos_previos - recepciones_previas`. |
| Resúmenes de órdenes por reconstruir | 6 | Deben recalcularse con `fecha_orden < periodo`. |
| Sensibilidad de planificación | 3 | Se evaluarán separadamente; no entran automáticamente al modelo principal. |
| Identificadores para agrupación | 4 | Conservan trazabilidad y estructura de dependencia; no compiten como efectos fijos. |
| Excluidas | 11 | Información contemporánea, latente, redundante o sintética. |

El universo principal tendrá **29 términos** cuando se reconstruyan los seis
resúmenes estrictos de órdenes: 22 existentes, una transformación y seis
resúmenes históricos.

## Candidatas principales ya disponibles

### Estructura y programación conocida

- `precio_unitario_referencia`
- `importe_referencia`
- `duracion_plan_dias`
- `peso_actividad`
- `n_predecesoras`
- `dias_desde_inicio_actividad`
- `tiempo_serie_dias`
- `mes_periodo`
- `clasificacion_oficial`
- `unidad_material`
- `tipologia_id`

El calendario y la programación siguen siendo simulados. Su disponibilidad al
lunes permite examinarlos anticipatoriamente, pero no convierte sus
coeficientes en evidencia empresarial.

### Recepciones y bodega anteriores al lunes

- `cantidad_recibida_acumulada`
- `lead_time_promedio_previo`
- `proporcion_entregas_parciales_previas`
- `recepciones_previas`
- `dias_desde_ultima_recepcion`
- `saldo_stock_previo`
- `consumo_proxy_28d_previo`
- `entradas_bodega_28d_previas`
- `movimientos_28d`
- `tipo_movimiento_previo`
- `dias_desde_ultimo_movimiento`

Además se construirá `movimientos_no_recepcion_previos` para separar el conteo
de recepciones del resto de los movimientos históricos.

Las 22 variables existentes presentan al menos 20 pares, variación y cobertura
completa después del preprocesamiento aprendido en el tramo de ajuste de los
tres escenarios. Esto acredita disponibilidad computacional, no relevancia ni
selección estadística.

## Resúmenes de órdenes que deben reconstruirse

Las versiones actuales incluyen órdenes fechadas el mismo lunes y no contienen
hora. Se encontraron:

| Escenario | Órdenes en un lunes de corte | Fechas de corte afectadas |
|---|---:|---:|
| Base | 2.220 | 89 |
| Favorable | 1.791 | 59 |
| Adverso | 2.150 | 102 |

Por ello no se usarán directamente los acumulados actuales. Antes de ajustar se
reconstruirán:

- `cantidad_ordenada_acumulada_previa`
- `valor_orden_acumulado_previo`
- `plazo_comprometido_promedio_previo`
- `ordenes_previas_estrictas`
- `dias_desde_ultima_orden_previa`
- `proveedor_ultimo_previo`

Todos utilizarán únicamente órdenes con `fecha_orden < periodo`. La ausencia de
órdenes anteriores se representará con el conteo cero y una categoría explícita
para proveedor; no se inventará una fecha ni un plazo.

## Sensibilidad de planificación

Las siguientes variables son conocidas antes de la semana, pero forman parte de
la curva planificada que puede reconstruir indirectamente el patrón simulado:

- `avance_programado_pct`
- `presupuesto_pct_periodo`
- `cantidad_presupuestada_periodo`

No se descartan del estudio. Se agregarán juntas en una sensibilidad separada
después de comparar los métodos con el universo principal. La diferencia entre
ambos resultados permitirá mostrar cuánto desempeño proviene de la
planificación simulada.

## Identificadores que no competirán como predictores fijos

- `proyecto_id`
- `material_id`
- `actividad_id`
- `partida_id`

Se conservan para agrupación de errores, trazabilidad, particiones y
diagnósticos. No entran como efectos fijos generales por cardinalidad,
anidamiento, niveles nuevos y, en el caso de partida, agregados múltiples y
ausencias.

## Exclusiones

- `avance_incremental_pct` y `avance_observado_pct`: se conocen al cierre y
  participan directamente en el mecanismo de consumo.
- `retraso_simulado_dias`: parámetro latente del generador, no medición semanal.
- `cantidad_comprada_periodo`: contiene compras de toda la semana objetivo.
- `tiene_predecesora` y `tiene_recepcion_previa`: duplican conteos conservados.
- `dias_hasta_fin_plan`: redundante en la representación de calendario tratada.
- `precio_compra_ultimo` y `precio_compra_promedio_acumulado`: repiten el precio
  de referencia, con diferencias de redondeo.
- `cantidad_movimientos_28d`: mezcla entradas y salidas; se conservan variables
  separadas y el conteo.
- `bodega_ultima`: código sintético determinado por el proyecto.

Las exclusiones son previas a Forward, Backward y Stepwise. No se basan en
valores p, correlaciones aisladas ni en cuál variable mejora el ajuste.

## Reconstrucción de órdenes completada

Se generaron copias analíticas en
`outputs/modelado_v4/base_comun_anticipatorio_v4/`. En cada escenario se
agregaron los seis campos terminados en `_previo` o `_estrictas`, calculados con
la regla única `fecha_orden < periodo`. No se reemplazaron los campos históricos
de las copias v2; las dos versiones quedan separadas para poder auditar la
diferencia.

La prueba comprobó que:

- las filas y `fila_origen` son idénticas a la base común anterior;
- `consumo_pct_requerimiento` permanece idéntico;
- ninguna orden incluida tiene fecha igual o posterior al período;
- conteos, días y plazos no son negativos;
- los tres escenarios tienen copias completas.

## Reglas para la siguiente etapa

1. Comprobar cobertura, categorías nuevas, rango y dependencias del diseño sobre
   las copias anticipatorias. **Completado:** la matriz tiene 183 columnas y
   rango 183/183 en los tres escenarios.
2. Congelar una misma muestra y codificación para los tres métodos.
3. Comparar Forward, Backward y Stepwise mediante AIC en ajuste y desempeño en
   validación temporal común.
4. Mantener la prueba final cerrada hasta elegir la referencia.
5. Repetir diagnósticos y errores estándar de sensibilidad.
6. Evaluar después la sensibilidad que agrega las tres variables de
   planificación.
7. Verificar cobertura separada de casas y edificios antes de atribuir alcance
   general al modelo.

## Evidencia reproducible

- Configuración: `config/modelado/elegibilidad_anticipatoria_v4.json`.
- Auditoría: `src/eda/auditar_universo_anticipatorio_v4.R`.
- Resultado: `docs/anexos/universo_anticipatorio_v4.json`.
- Reconstrucción: `src/eda/reconstruir_ordenes_previas_anticipatorias_v4.R`.
- Copias analíticas: `outputs/modelado_v4/base_comun_anticipatorio_v4/`.
- Prueba: `tests/verificar_reconstruccion_ordenes_anticipatorias_v4.R`.
- Matriz común: `src/eda/preparar_matriz_anticipatoria_v4.R` y
  `outputs/modelado_v4/matriz_anticipatoria_v4/`.
- Prueba de rango: `tests/verificar_matriz_anticipatoria_v4.R`.

Resultado de la auditoría:

`OK: 47 decisiones; 22 términos existentes, 1 derivado, 6 por reconstruir y 3 de sensibilidad.`

No se ajustaron modelos, no se consultó la prueba final y no se modificaron el
dashboard, las bases simuladas ni `data/raw`.
