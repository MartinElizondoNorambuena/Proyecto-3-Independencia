# EDA de las bases simuladas

Esta etapa revisa la estructura, calidad, trazabilidad y comportamiento descriptivo de las bases sintéticas antes de construir el dashboard. No entrena modelos ni presenta los resultados como evidencia observada de la empresa.

## Orden de ejecución

Desde la raíz del proyecto:

```powershell
python src/simulacion/generar_bases.py
python src/simulacion/validar_bases.py
python src/eda/30_eda_simulacion.py
python src/eda/validar_eda_simulacion.py
```

Las dependencias están declaradas en `requirements_presto.txt`.

## Diagnósticos producidos

- Inventario de filas y columnas por base y escenario.
- Duplicados según las llaves declaradas y nulos por variable.
- Consistencia de porcentajes, secuencias temporales, cantidades y saldo de stock.
- Cobertura de la trazabilidad presupuesto–orden–recepción–bodega–consumo.
- Distribuciones descriptivas por escenario.
- Comparación entre cantidades presupuestadas, compradas y consumo proxy.
- Serie temporal de avance programado, avance observado y consumo proxy.
- Correlaciones de Pearson descriptivas por proyecto y escenario, marcadas expresamente como asociaciones inducidas por la simulación.

## Salidas

- Tablas: `data/processed/eda_simulacion/`
- Informe: `reports/eda_simulacion/DIAGNOSTICO_EDA_SIMULACION.md`
- Figuras: `reports/eda_simulacion/figures/`

El futuro dashboard debe consumir estas salidas validadas. Cuando lleguen las bases reales, se reemplazará la capa de entrada y se conservarán, en la medida en que sus variables lo permitan, los mismos diagnósticos y contratos de datos.
