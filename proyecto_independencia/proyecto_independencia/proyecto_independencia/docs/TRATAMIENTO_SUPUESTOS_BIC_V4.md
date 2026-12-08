# Tratamientos del modelo BIC anticipatorio

Se conservaron las mismas variables BIC por escenario y la separación temporal. Sobre ajuste se probaron: regresión lineal, regresión lineal con spline natural de tres grados de libertad para días desde el inicio de la actividad, y regresión fraccional quasibinomial con enlace logit. HC3 y errores agrupados por serie proyecto–actividad–material–unidad se calcularon como análisis de incertidumbre del lineal. La muestra de prueba no se utilizó.

| Escenario | RMSE lineal | RMSE con spline | RMSE fraccional |
|---|---:|---:|---:|
| Base | 11,917 | **11,082** | 11,445 |
| Favorable | 13,110 | **11,680** | 12,475 |
| Adverso | 9,932 | **9,719** | 9,843 |

La mejora de la spline es descriptiva de esta validación y no certifica un modelo final. RESET, Breusch–Pagan y Shapiro–Wilk siguen rechazando sus hipótesis nulas en los tres escenarios, tanto para lineal como para la variante flexible (p < 0,001). La correlación residual semanal absoluta mediana sigue aproximadamente entre 0,45 y 0,74. Por tanto, la spline no resuelve los problemas de residuos ni dependencia.

HC3 cambia los errores estándar, no los coeficientes ni las predicciones. La mediana de la razón HC3/error usual fue aproximadamente 1,23 en base, 1,24 en favorable y 1,11 en adverso. Los errores agrupados por serie también se guardaron, pero sus razones frente a los usuales fueron menores que uno y deben auditarse antes de inferencia; no se interpretan como corrección automática de la dependencia temporal.

El paso siguiente es examinar la estructura repetida de las series y comparar una especificación temporal explícita y un tratamiento de varianza más adecuado. No se deben seleccionar más cambios usando el período de prueba ya consultado en la corrida AIC.
