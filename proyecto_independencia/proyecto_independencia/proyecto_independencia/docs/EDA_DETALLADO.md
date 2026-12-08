# EDA detallado por dimensiones

Esta capa transforma los diagnósticos generales en tablas descriptivas comparables por proyecto, clasificación oficial, actividad, material y tipología. Utiliza las bases simuladas y las anclas reales del Maestro; este script no ajusta modelos. La regresión se ejecuta en una etapa separada de la aplicación integrada `dashboard_unico.R`.

## Ejecución

```powershell
python src\eda\31_eda_detallado.py
python src\eda\validar_eda_detallado.py
```

## Criterios

- Se respetan las clasificaciones oficiales `DS19`, `DS49`, `DS01` e `Inmobiliaria`.
- `DS01` se mantiene en el dominio de resultados con cero proyectos, porque la entrega actual no contiene proyectos de esa clasificación.
- Las comparaciones agregadas entre presupuesto, compra y consumo proxy se expresan como valores monetarios de referencia. Esto evita sumar directamente cantidades de materiales con unidades incompatibles.
- El valor del consumo proxy se calcula con el precio unitario de referencia. Es una equivalencia analítica simulada, no un costo contable observado.
- La tipología vacía en `consumo_analitico` se recupera únicamente mediante un cruce exacto con `maestro_presupuesto` por proyecto, actividad, material y unidad.
- Las actividades sin flujo presupuestario se conservan con valores monetarios iguales a cero para no perder la cobertura del Gantt simulado.

## Productos

Las seis tablas de salida se guardan en `data/processed/eda_detallado`. El informe y las cuatro figuras se guardan en `reports/eda_detallado`.

Estas tablas alimentan la capa descriptiva del dashboard. El EDA precede a la selección de predictores; la aplicación integrada ejecuta después la regresión lineal múltiple configurable. Los resultados de modelo usan datos simulados y se presentan como demostración metodológica.
