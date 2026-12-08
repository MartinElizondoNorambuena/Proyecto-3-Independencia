# Diagnóstico EDA de las bases simuladas

> Los patrones descritos pertenecen a escenarios sintéticos. No representan evidencia observada de Constructora e Inmobiliaria Independencia.

Ejecución: `SIM-20261021-v2`. Semilla base: `20261021`.

## Cobertura

| base                | escenario   |   filas |   columnas |
|:--------------------|:------------|--------:|-----------:|
| maestro_presupuesto | comun       |   14622 |         12 |
| programacion_obra   | comun       |     153 |         12 |
| avance_obra         | adverso     |    1119 |         10 |
| avance_obra         | base        |     829 |         10 |
| avance_obra         | favorable   |     700 |         10 |
| ordenes_compra      | adverso     |   14622 |         16 |
| ordenes_compra      | base        |   14622 |         16 |
| ordenes_compra      | favorable   |   14622 |         16 |
| recepciones         | adverso     |   21224 |         14 |
| recepciones         | base        |   18362 |         14 |
| recepciones         | favorable   |   16094 |         14 |
| movimientos_bodega  | adverso     |  107445 |         16 |
| movimientos_bodega  | base        |  104583 |         16 |
| movimientos_bodega  | favorable   |  102315 |         16 |
| consumo_analitico   | adverso     |   95391 |         15 |
| consumo_analitico   | base        |   95391 |         15 |
| consumo_analitico   | favorable   |   95391 |         15 |

## Controles de consistencia

| control                           |   resultado |   esperado | estado   | detalle                                                  |
|:----------------------------------|------------:|-----------:|:---------|:---------------------------------------------------------|
| avance_fuera_0_100                |           0 |          0 | OK       | Porcentajes planificados u observados fuera del dominio. |
| avance_no_monotono                |           0 |          0 | OK       | Descensos dentro de una actividad.                       |
| fecha_comprometida_antes_orden    |           0 |          0 | OK       | Secuencia temporal de compra.                            |
| recepcion_antes_orden             |           0 |          0 | OK       | Secuencia orden-recepción.                               |
| stock_negativo                    |           0 |          0 | OK       | Saldo reconstruido.                                      |
| cantidades_no_positivas_orden     |           0 |          0 | OK       | Cantidad ordenada.                                       |
| cantidades_no_positivas_recepcion |           0 |          0 | OK       | Cantidad recibida.                                       |

Controles que requieren revisión: **0**. Nulos en columnas de clave: **0**.

## Trazabilidad

| escenario   |   actividades_con_avance_pct |   flujos_presupuesto_con_orden_pct |   ordenes_con_recepcion_pct |   recepciones_con_entrada_pct |   salidas_vinculadas_actividad_pct |   cobertura_consumo_media_pct |
|:------------|-----------------------------:|-----------------------------------:|----------------------------:|------------------------------:|-----------------------------------:|------------------------------:|
| favorable   |                          100 |                                100 |                         100 |                           100 |                             95.015 |                           100 |
| base        |                          100 |                                100 |                         100 |                           100 |                             84.999 |                           100 |
| adverso     |                          100 |                                100 |                         100 |                           100 |                             70.14  |                           100 |

## Resumen por escenario

| escenario   |   proyectos |   materiales |   valor_compras_clp |   cantidad_comprada |   lead_time_medio_dias |   lead_time_p90_dias |   recepciones_parciales_pct |   retraso_avance_medio_dias |   retraso_avance_max_dias |   stock_minimo |   cantidad_presupuestada |   cantidad_consumo_proxy |
|:------------|------------:|-------------:|--------------------:|--------------------:|-----------------------:|---------------------:|----------------------------:|----------------------------:|--------------------------:|---------------:|-------------------------:|-------------------------:|
| favorable   |           9 |         1654 |         3.15214e+10 |         3.22686e+07 |                  5.575 |                    8 |                      18.293 |                       1.275 |                         8 |          0.002 |              3.22686e+07 |              2.91805e+07 |
| base        |           9 |         1654 |         3.30975e+10 |         3.38821e+07 |                 12.174 |                   17 |                      40.736 |                       7.654 |                        22 |          0.002 |              3.22686e+07 |              2.64913e+07 |
| adverso     |           9 |         1654 |         3.46736e+10 |         3.54955e+07 |                 27.3   |                   36 |                      62.213 |                      20.895 |                        50 |          0.001 |              3.22686e+07 |              2.08574e+07 |

## Relación avance–consumo

Se calcula una correlación de Pearson únicamente como descripción de los datos simulados. No se interpreta como resultado inferencial ni como desempeño empresarial.

| escenario   | proyecto_id   |   n_periodos |   correlacion_pearson_descriptiva | advertencia                                                                |
|:------------|:--------------|-------------:|----------------------------------:|:---------------------------------------------------------------------------|
| adverso     | PRY-001       |           28 |                            0.1564 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-002       |           80 |                           -0.292  | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-003       |           77 |                           -0.5158 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-004       |           75 |                           -0.4927 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-005       |           82 |                           -0.3708 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-006       |           91 |                            0.282  | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-007       |           44 |                           -0.3354 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-008       |          108 |                           -0.5787 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| adverso     | PRY-009       |           36 |                           -0.4445 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-001       |           25 |                            0.1274 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-002       |           76 |                           -0.2676 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-003       |           76 |                           -0.5733 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-004       |           76 |                           -0.5406 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-005       |           77 |                           -0.3725 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-006       |           88 |                            0.2931 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-007       |           42 |                           -0.4388 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-008       |          107 |                           -0.6374 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| base        | PRY-009       |           36 |                           -0.4852 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-001       |           24 |                            0.1277 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-002       |           75 |                           -0.3857 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-003       |           72 |                           -0.6695 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-004       |           71 |                           -0.6361 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-005       |           73 |                           -0.4452 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-006       |           86 |                            0.2933 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-007       |           40 |                           -0.5466 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-008       |          104 |                           -0.7124 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |
| favorable   | PRY-009       |           32 |                           -0.6017 | Asociación inducida por reglas de simulación; no es evidencia empresarial. |

## Productos

Las tablas completas están en `data/processed/eda_simulacion` y las figuras en `reports/eda_simulacion/figures`.
No se ajustaron modelos estadísticos ni políticas de compra.
