# Limpieza del proyecto Independencia

Esta copia fue depurada antes de construir el nuevo maestro de proyectos, la simulación operacional y el EDA por proyecto.

## Criterio de limpieza

Se eliminaron scripts y salidas que correspondían a exploraciones puntuales, inventarios de archivos/hojas, hashes, diagnósticos ya superados y el EDA global anterior. Se conservaron las bases originales y los scripts que todavía sostienen la integración y validación de Presto con las bases de tipologías.

## Bases originales

La carpeta `data/raw/` se conserva íntegra. No se modificó ni eliminó ninguna base original de Constructora Independencia.

## Scripts conservados

- `src/10_completar_factores.py`: identifica la relación entre hojas de tipología y tipologías de Presto y recupera el factor `N Viv.`.
- `src/14_catalogo_final.py`: construye el catálogo canónico final a partir de los cruces ya validados.
- `src/15_diccionario_variables.py`: genera los diccionarios de variables de Presto y bases de tipología.
- `src/eda/17_consolidar_presto.py`: consolida las bases Presto.
- `src/eda/18_verificar_presto.py`: realiza validaciones estructurales sobre Presto.
- `src/eda/20_consolidar_batalla.py`: consolida las bases de tipologías/validación.
- `src/eda/22_verificar_batalla_v2.py`: revisión actualizada de cobertura, códigos y unidades.
- `src/eda/23_verificar_cruce_final.py`: validación final del cruce recursos/partidas entre las fuentes.
- `src/eda/presto_criterios.py`: criterios compartidos usados por la validación de Presto.
- `tests/validar_presto.py`: pruebas de validación de Presto.

## Scripts eliminados

Se eliminaron los scripts `00` a `03`, `13`, toda la carpeta `src/exploracion/`, y los scripts `19`, `20a`, `21`, `24` y `25` porque cumplían funciones de descubrimiento inicial, diagnóstico puntual, validaciones posteriormente reemplazadas o el EDA global que ya no será el producto principal.

## Datos intermedios

Se conservaron únicamente:

- `data/interim/factores_encontrados.csv`
- `data/interim/eda/presto_consolidado.csv`
- `data/interim/eda/presto_consolidado_reporte.csv`
- `data/interim/eda/batalla_consolidado.csv`
- `data/interim/eda/batalla_consolidado_reporte.csv`

Las demás salidas intermedias se eliminaron porque pueden regenerarse y no forman parte de las bases originales ni de los productos finales.

## Próximo paso

Construir un maestro de proyectos y variables con la clasificación oficial `DS19`, `DS49`, `DS01` e `Inmobiliaria`, respetando la definición de `N Viv.` utilizada por Constructora Independencia. Luego se documentarán las variables reales, simuladas, derivadas y los supuestos externos antes de crear datos operacionales simulados.
