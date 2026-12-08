# EDA detallado de las bases simuladas

> Todos los resultados operacionales son sintéticos. Los nombres, clasificaciones y anclas presupuestarias provienen del Maestro; no representan desempeño observado de la empresa.

## Cobertura de dimensiones

| dimension                    |   cobertura_pct | fuente            | interpretacion                                      |
|:-----------------------------|----------------:|:------------------|:----------------------------------------------------|
| clasificacion_proyecto       |         100     | Maestro           | Clasificación oficial presente.                     |
| representacion_DS01          |           0     | Maestro           | No se inventan proyectos para completar el dominio. |
| tipologia_presupuesto        |          94.912 | Presupuesto       | Disponibilidad original.                            |
| tipologia_consumo_origen     |           0     | Consumo simulado  | Disponibilidad original.                            |
| tipologia_consumo_recuperada |          96.318 | Cruce presupuesto | Recuperación por llave exacta.                      |
| actividad_salida_bodega      |          83.385 | Bodega            | Cobertura global de salidas.                        |

La clasificación DS01 forma parte del dominio oficial, pero no hay proyectos DS01 en los nueve archivos actuales. Se conserva con cero proyectos en las tablas de cobertura.

`tipologia_id` está vacía en la salida original de consumo simulado. El EDA la recupera únicamente cuando existe una coincidencia exacta con el presupuesto por proyecto, actividad, material y unidad.

## Escenario base por proyecto

| proyecto_id   | nombre                                       | clasificacion_oficial   |   valor_presupuesto_referencia |   ratio_valor_compra_presupuesto |   ratio_valor_proxy_presupuesto |   lead_time_medio_dias |   salidas_vinculadas_actividad_pct |
|:--------------|:---------------------------------------------|:------------------------|-------------------------------:|---------------------------------:|--------------------------------:|-----------------------:|-----------------------------------:|
| PRY-001       | Hacienda La Esmeralda - Edificio Hacienda IV | Inmobiliaria            |                    4.3981e+07  |                           1.058  |                          0.8439 |                12.5882 |                            83.3333 |
| PRY-002       | Edificio Don Sebastián de Rauquén            | DS19                    |                    2.54232e+09 |                           1.0478 |                          0.7828 |                12.1052 |                            85.0384 |
| PRY-003       | Batalla de Lircay II                         | DS19                    |                    6.22439e+09 |                           1.0508 |                          0.7879 |                12.2648 |                            84.9811 |
| PRY-004       | Parque Bicentenario V                        | DS19                    |                    4.48384e+09 |                           1.0582 |                          0.8073 |                12.0725 |                            84.6725 |
| PRY-005       | Brisas de Pencahue                           | DS49                    |                    4.90985e+09 |                           1.0631 |                          0.7865 |                12.2436 |                            85.075  |
| PRY-006       | Brisas de Loncomilla                         | DS49                    |                    1.03226e+10 |                           1.0463 |                          0.8074 |                12.1682 |                            85.2277 |
| PRY-007       | Parque Bellavista III                        | Inmobiliaria            |                    5.49195e+08 |                           1.0443 |                          0.8049 |                12.168  |                            84.8118 |
| PRY-008       | Viñedos de Rauquén                           | Inmobiliaria            |                    1.26857e+09 |                           1.0484 |                          0.81   |                12.1473 |                            84.906  |
| PRY-009       | Parque San Valentín II                       | Inmobiliaria            |                    1.17672e+09 |                           1.0473 |                          0.8219 |                12.1084 |                            85.5962 |

## Escenario base por clasificación

| escenario_id   | clasificacion_oficial   |   proyectos |   valor_presupuesto_referencia |   valor_compras |   valor_consumo_proxy_referencia |   lead_time_medio_dias |   entregas_parciales_pct |   salidas_vinculadas_actividad_pct |   retraso_medio_actividad_dias |   avance_observado_ultimo_pct |   ratio_valor_compra_presupuesto |   ratio_valor_proxy_presupuesto |
|:---------------|:------------------------|------------:|-------------------------------:|----------------:|---------------------------------:|-----------------------:|-------------------------:|-----------------------------------:|-------------------------------:|------------------------------:|---------------------------------:|--------------------------------:|
| base           | DS19                    |           3 |                    1.32506e+10 |     1.39489e+10 |                      1.05139e+10 |                12.1475 |                  41.2632 |                            84.8973 |                         7.4917 |                       94.3551 |                           1.0527 |                          0.7935 |
| base           | DS49                    |           2 |                    1.52324e+10 |     1.60205e+10 |                      1.21958e+10 |                12.2059 |                  40.2659 |                            85.1514 |                         7.6848 |                       93.169  |                           1.0517 |                          0.8006 |
| base           | DS01                    |           0 |                  nan           |   nan           |                    nan           |               nan      |                 nan      |                           nan      |                       nan      |                      nan      |                         nan      |                        nan      |
| base           | Inmobiliaria            |           4 |                    3.03847e+09 |     3.18237e+09 |                      2.4739e+09  |                12.253  |                  40.1732 |                            84.6618 |                         7.7672 |                       94.129  |                           1.0474 |                          0.8142 |

## Alcance

Se generaron 27 filas proyecto-escenario, 12 filas clasificación-escenario, 459 filas actividad-escenario, 16356 filas material-escenario y 1392 filas tipología-escenario.

Las razones agregadas utilizan valores monetarios de referencia para evitar sumar cantidades con unidades incompatibles. El valor del consumo proxy usa el precio unitario de referencia y no equivale a un costo contable observado.

No se ajustaron modelos estadísticos, predictivos ni políticas de compra.
