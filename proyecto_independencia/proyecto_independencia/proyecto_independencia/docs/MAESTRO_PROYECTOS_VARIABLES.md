# Maestro de Proyectos y Variables

## Alcance

Maestro integrado desde las fuentes disponibles, sin ejecutar simulación ni nuevo EDA. Los scripts y productos existentes se conservan. `data/raw` es de solo lectura y sus carpetas no se renombran.

## Estructura y relaciones

- `config/maestro/contrato.json`: vocabularios, campos obligatorios y relaciones previstas.
- `config/maestro/proyectos.json`: una fila lógica por proyecto, ID estable, fuente Presto y estado de clasificación.
- `config/maestro/variables.json`: diccionario integrado de 22 variables de Presto y Batalla; no reemplaza los diccionarios completos existentes.
- `src/maestro/validar_maestro.py`: valida los registros y rutas sin escribir archivos.

Los identificadores PRY se asignaron una vez; no deben renumerarse al agregar proyectos. Los nombres son etiquetas de trabajo, pendientes de revisión institucional. El registro se inició con las nueve fuentes del reporte Presto conservado y se verificó su existencia local.

El contrato conserva como diseño futuro una tabla proyecto_tipologia que contendrá una fila por `(proyecto_id, tipologia_id)`. Las observaciones enlazarán esa clave con `variable_id` y `fuente_id`, preservando archivo, hoja, columna, unidad y estado de validación. Si hay varias versiones o períodos, deberán agregarse a la clave antes de cargar valores. No se crean observaciones ni valores simulados en esta etapa.

## Clasificación

El dominio oficial es DS19, DS49, DS01 e Inmobiliaria. `Departamentos` describe una forma de vivienda y no es una clasificación oficial. INMB se normaliza como Inmobiliaria sin renombrar la carpeta original. DS01 está permitido aunque no se ha identificado un proyecto confirmado de esa clase.

Se respeta la clasificación entregada por Constructora Independencia para los nueve proyectos:

- DS19: Edificio Don Sebastián de Rauquén, Batalla de Lircay II y Parque Bicentenario V.
- DS49: Brisas de Pencahue y Brisas de Loncomilla.
- Inmobiliaria: Hacienda La Esmeralda – Edificio Hacienda IV, Parque Bellavista III, Viñedos de Rauquén y Parque San Valentín II.

Procedencia: siete clasificaciones fueron confirmadas por el usuario a partir de información de la constructora. Las dos restantes fueron confirmadas por correo electrónico de Constructora e Inmobiliaria Independencia, recibido el 2026-10-21: Hacienda IV como “Inmobiliario”, normalizado al dominio `Inmobiliaria`, y Don Sebastián como `DS19`. Los nombres de las hojas revisadas describen principalmente tipologías y no acreditan por sí solos el programa de todos los proyectos. No se presenta esta confirmación como certificación regulatoria externa.

Las nueve clasificaciones están confirmadas. Las cantidades oficiales de departamentos o viviendas de Hacienda IV y Don Sebastián siguen pendientes: el correo confirmó únicamente su clasificación. No se infieren esas cantidades desde el nombre del archivo ni desde el factor de una partida.

## N Viv.

**N Viv. representa el número de viviendas según criterio interno de Constructora Independencia: un pareo completo cuenta como una unidad y cada departamento como una vivienda.**

No multiplicar los pareos por dos. El factor corresponde a la tipología dentro del proyecto y puede repetirse en numerosas filas de recursos: esas repeticiones no son viviendas adicionales. Para un total futuro, validar una sola observación por tipología residencial, excluir equipamiento y resolver faltantes antes de sumar. No convertir nulos a cero ni extraer cantidades de los nombres de archivo.

## Trazabilidad y pendientes

Cada variable distingue real, derivada, simulada o supuesto_externo. Las dos últimas categorías quedan reservadas; no se generan valores. La procedencia real indica fuente observada, no validación automática. Completar el diccionario a partir de los diccionarios conservados y validar unidades, granularidad y correspondencias antes de construir productos analíticos.

La estructura inspeccionada coincide con LIMPIEZA_PROYECTO.md: se conservan los scripts 10, 14, 15, 17, 18, 20, 22, 23, presto_criterios y tests/validar_presto.py, además de los cinco intermedios descritos allí. No aparecen los antiguos scripts 24 y 25.

Ajuste de rutas y criterio interno:

- Los scripts 10, 14, 15, 17, 20, 22 y 23 resuelven sus rutas desde su ubicación dentro del proyecto; no dependen de la carpeta de trabajo de la terminal.
- El resumen del catálogo cuenta una unidad por pareo completo o departamento y excluye equipamiento. Factores ausentes, negativos, no enteros o tipologías repetidas dejan el total pendiente. Solo resume tipologías residenciales catalogadas en Batalla; no certifica cobertura completa del proyecto.
- El generador del diccionario explicita el criterio de N Viv. Los CSV históricos no se regeneran con este cambio; para actualizar el diccionario se debe ejecutar el script 15 en una etapa posterior.
- El catálogo histórico conserva INMB y Departamentos. No consumir su campo serie como clasificación oficial del maestro sin resolver su correspondencia.
- `tests/validar_presto.py` depende de scripts y salidas del antiguo EDA que fueron eliminados. Su adaptación queda pendiente; la prueba específica de este cambio es `python tests/test_n_viv.py`.

## Verificación

Desde la raíz real del proyecto (la carpeta que contiene data y src):

```powershell
python src/maestro/validar_maestro.py
```

El validador usa rutas relativas a su propio archivo, solo biblioteca estándar y no crea productos. Una validación correcta permite clasificaciones pendientes: comprueba estructura y consistencia, no certifica la clasificación oficial ni los valores fuente.

## Integración de fuentes disponibles

Ejecutar desde cualquier directorio:

```powershell
python src/maestro/construir_maestro.py
python tests/test_maestro_integrado.py
```

La primera orden se muestra relativa a la raíz del proyecto; si la terminal está en otra ubicación, usar la ruta completa del script. El script resuelve las entradas desde su ubicación. Requiere openpyxl para lectura, ahora declarado en requirements_presto.txt. Si no está instalado en el entorno Python, ejecutar `python -m pip install -r requirements_presto.txt` antes de reconstruir. La instalación del paquete de cambios no requiere ejecutar Python.

Salidas: `data/processed/maestro/maestro.json` y `reports/maestro/REVISION_MAESTRO.md`. Se reconstruyen solo estos dos productos. No se modifica la configuración ni ninguna fuente. `--salida` permite una raíz alternativa para probar.

El maestro reúne proyectos, variables y agrupaciones. La clave de agrupación combina ID de proyecto, Capitulo y Capitulos; su ID es un hash estable de esa clave. Una agrupación bajo VIVIENDAS es una tipología residencial; los otros subcapítulos se conservan como agrupaciones presupuestarias y no como viviendas. Las etiquetas CASA y PAREO proporcionan categoría propuesta, sin confirmar clasificación oficial. En edificios la cantidad de departamentos queda pendiente: el factor 1 de una partida no es una vivienda.

Cada agrupación registra fuente, hoja, columna y rangos de filas Excel. Los factores se contrastan por agrupación y cantidad de filas con el consolidado conservado. La coincidencia con el catálogo y el ratio histórico se etiqueta como contraste histórico; no se recalcula el ratio desde Batalla. No se validan en esta etapa los importes ni cantidades de todos los recursos.

Los diccionarios se integran conservando los cinco IDs existentes de Presto y distinguiendo variables homónimas de Batalla. Las descripciones, notas y bibliografía históricas se conservan como metadatos no revalidados. Las columnas archivo_origen y subcarpeta son trazabilidad técnica, no variables de negocio adicionales. No se generan observaciones de recursos ni variables simuladas.

Para actualizar clasificaciones, editar `config/maestro/proyectos.json` con respaldo verificable y reconstruir. Los faltantes reales permanecen pendientes. El contrato v1 conserva las relaciones futuras de observaciones por recurso; `maestro.json` declara su propia versión 2 y contiene agrupaciones y diccionario, no una tabla de observaciones completa.
