# Selección anticipatoria de variables — versión 4

## Qué se ejecutó

Se aplicaron Forward AIC, Backward AIC y Stepwise AIC sobre la misma matriz anticipatoria y las mismas filas de ajuste y validación para los tres escenarios. La matriz solo contiene información disponible hasta el inicio de cada período; por eso la prueba temporal final quedó reservada y no se consultó en esta etapa.

La variable `proveedor_ultimo_previo` se mantuvo en la base reconstruida para trazabilidad, pero no entró en la matriz principal porque era una combinación exacta de `ordenes_previas_estrictas` y generaba alias numérico. Esta decisión evita coeficientes no identificables.

## Resultado de la selección

| Escenario | Términos retenidos | Métodos que coincidieron | R² ajustado | RMSE de validación | MAE de validación | Cobertura válida |
|---|---:|---|---:|---:|---:|---:|
| Favorable | 23 | Forward = Backward = Stepwise | 0,358 | 13,171 | 10,687 | 96,5 % |
| Base | 22 | Forward = Backward = Stepwise | 0,348 | 11,948 | 9,326 | 86,8 % |
| Adverso | 22 | Forward = Backward = Stepwise | 0,327 | 9,942 | 7,683 | 71,5 % |

En cada escenario los tres métodos produjeron el mismo conjunto de términos y las mismas métricas de validación. Esto no significa que exista un modelo definitivo: significa que, bajo esta matriz, criterio AIC y partición temporal, los tres recorridos llegaron al mismo resultado.

## Lectura metodológica

El resultado es más defendible que la corrida circular anterior porque la selección usa únicamente predictores disponibles antes del período de respuesta y no usa la prueba final. El número relativamente alto de términos refleja que el consumo depende de historia de recepciones, bodega, órdenes, calendario, actividad y clasificación; no se impuso de antemano un conjunto pequeño.

Antes de incorporar un modelo al dashboard se deben revisar los diagnósticos de residuos, colinealidad, estabilidad temporal y el desempeño en la prueba final. Las métricas de validación se presentan como evidencia exploratoria, no como conclusión empresarial definitiva.

## Archivos de evidencia

- `outputs/modelado_v4/seleccion_anticipatoria_v4/manifest.json`
- `outputs/modelado_v4/seleccion_anticipatoria_v4/base.rds`
- `outputs/modelado_v4/seleccion_anticipatoria_v4/favorable.rds`
- `outputs/modelado_v4/seleccion_anticipatoria_v4/adverso.rds`
- `tests/verificar_seleccion_anticipatoria_v4.R`
