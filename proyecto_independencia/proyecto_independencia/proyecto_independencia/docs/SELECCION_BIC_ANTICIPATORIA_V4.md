# Selección anticipatoria con BIC

Se ejecutaron Forward, Backward y Stepwise con penalización BIC (`log(n)` por coeficiente) sobre las mismas 28 variables candidatas, filas de ajuste y validación temporal usadas en la corrida AIC. Cada factor categórico entra o sale como bloque completo. La prueba final no intervino en esta elección.

| Escenario | AIC: términos / coeficientes / RMSE validación | BIC de referencia: términos / coeficientes / RMSE validación |
|---|---|---|
| Base | 22 / 171 / 11,948 | 17 / 52 / 11,917 |
| Favorable | 23 / 172 / 13,171 | 16 / 51 / 13,110 |
| Adverso | 22 / 171 / 9,942 | 17 / 52 / 9,932 |

BIC reduce sustancialmente el tamaño del modelo sin empeorar el RMSE de validación de estas corridas. En favorable, Forward y Stepwise retuvieron 16 términos y Backward 18; los tres métodos no son idénticos en ese escenario. La referencia se elige por menor RMSE de validación y, ante empate, menor número de coeficientes y BIC.

Se calcularon nuevamente los diagnósticos sobre la muestra de ajuste. RESET y Breusch–Pagan siguen rechazando sus hipótesis nulas en los tres escenarios (p < 0,001), por lo que la mayor parsimonia no resuelve por sí sola los problemas de forma funcional y heterocedasticidad. Los GVIF ajustados máximos son 4,29, 3,66 y 3,98. El modelo se presenta como análisis exploratorio con datos simulados.

La auditoría de la prueba final que se ve en el dashboard corresponde a la corrida AIC anterior y está rotulada como tal. No constituye una evaluación independiente del modelo BIC. Para el informe final hay que decidir cómo presentar una evaluación adicional de BIC sin denominarla una nueva prueba reservada, dado que el período final ya fue consultado para AIC.
