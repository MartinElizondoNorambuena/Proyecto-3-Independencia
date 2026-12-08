# Ejecución del dashboard final

El dashboard conserva el diseño institucional, el logo y los filtros de escenario, tipo de proyecto y proyecto. Utiliza las bases empresariales disponibles y las bases simuladas autorizadas. No modifica `data/raw`.

## Opción recomendada: un solo script

1. Mantener completa la carpeta `proyecto_independencia` con `dashboard_unico.R`, `data`, `config` y `www`.
2. Abrir `dashboard_unico.R` en RStudio.
3. Presionar **Source**.
4. Si aparece el selector, elegir la carpeta raíz `proyecto_independencia`.

El script instala automáticamente `shiny` y `htmltools` si no están disponibles. Después abre el dashboard en el navegador.

También puede ejecutarse desde la consola de R:

```r
source("dashboard_unico.R", encoding = "UTF-8")
```

## Opción modular para desarrollo

Desde la raíz del proyecto:

```r
source("src/eda/dashboard_app.R", encoding = "UTF-8")
```

## Contenido

El dashboard está organizado en cinco pestañas:

1. Contexto del proyecto y origen de los datos.
2. EDA e indicadores KPI.
3. Etapas y metodologías estadísticas.
4. Preparación, diagnóstico y validación.
5. Resultados y aplicaciones de las etapas 01–03.

En la primera pestaña se incluyen dos diccionarios separados:

- **Datos empresariales:** documenta las 18 variables de Presto consolidado y las 9 variables de la sábana de materiales, incluyendo definición, unidad, tratamiento, vacíos observados y precauciones.
- **Datos simulados y derivados:** documenta las 95 combinaciones base-variable de las siete bases, incluyendo definición, regla aplicada, fuente citada, alcance del respaldo, origen del valor y estado de definición/calibración.

La ficha de cada base separa cuatro asuntos: para qué se usa, qué dato empresarial sirve de referencia, qué regla se aplicó y qué parte respalda la literatura. Los parámetros numéricos se muestran aparte como valores de sensibilidad.

En el diccionario, **Fuente citada** identifica la referencia; **Tipo de respaldo** y **Qué respalda la fuente** aclaran si la referencia respalda el proceso, una regla de cálculo o una estructura conceptual; **Origen del valor actual** indica si la cifra proviene de Presto, de un cálculo o de la configuración de sensibilidad. Una cita puede apoyar la importancia de registrar órdenes, recepciones, avance o bodega sin validar los porcentajes, plazos o distribuciones elegidos para el escenario. Estos números no se estimaron con registros operacionales de Independencia ni se copiaron de los artículos.

El precio unitario de compra conserva el valor de referencia de Presto, sin variación aleatoria. Las cantidades de compra pueden usar el factor de cantidad del escenario; esto no altera el precio unitario. Las referencias y el análisis por variable están desarrollados en `docs/RESPALDO_SIMULACION_Y_ADAPTACION_CHILE.md` y `docs/REVISION_LITERATURA_PARAMETRIZACION.md`.

La etapa 02 aplica Friedman y comparaciones pareadas de Wilcoxon con corrección de Holm cuando existe información suficiente por material y unidad.

La etapa 03 sigue este orden obligatorio:

1. El EDA evalúa la variación y la relación descriptiva de cada predictor con el consumo estimado.
2. Solo las variables que alcanzan el criterio exploratorio declarado pasan a selección.
3. Forward, backward y stepwise bidireccional se ejecutan por AIC dentro del conjunto de entrenamiento.
4. Los modelos se comparan mediante RMSE y MAE en un período de validación posterior.
5. El modelo elegido se vuelve a estimar con entrenamiento más validación y se evalúa una sola vez en el período de prueba.

La separación es temporal: 70% entrenamiento, 15% validación y 15% prueba. El MRP inicial permanece limitado a requerimientos brutos.

## Presentación de los gráficos

Los gráficos muestran solamente título, ejes, leyendas y valores necesarios. No contienen textos automáticos de interpretación, instrucciones sobre cómo leerlos, descripciones de patrones ni explicaciones sobre lo que representa cada punto. Las decisiones metodológicas, definiciones y resultados estadísticos se presentan en tablas y secciones separadas.

## Advertencia de interpretación

Las pruebas, la selección de variables, los coeficientes, las métricas y los requerimientos se calculan con datos simulados autorizados para demostrar el procedimiento. No son evidencia empírica ni predicciones validadas de Constructora Independencia. Los hallazgos y la selección deben repetirse con datos reales. Un MRP completo requeriría inventario real, recepciones abiertas, stock de seguridad, reglas de lote y tiempos de liberación confirmados.

## Verificación técnica

Desde la raíz del proyecto puede ejecutarse:

```powershell
python -m unittest discover -s tests -v
```

El archivo `src/eda/construir_dashboard_unico.py` permite regenerar el script único después de modificar algún módulo.
