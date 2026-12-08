# Revisión del Maestro de Proyectos y Variables

Integración de fuentes disponibles. Las cantidades siguientes usan el criterio interno: pareo completo = una unidad; departamento = una vivienda. Son conteos observados, no certificaciones de cobertura contractual.

| Proyecto | Filas Presto | Tipologías residenciales | Con contraste histórico | N Viv. interno observado | Clasificación oficial |
| --- | ---: | ---: | ---: | ---: | --- |
| Hacienda La Esmeralda - Edificio Hacienda IV | 58 | 0 | 0 | Pendiente | Inmobiliaria |
| Edificio Don Sebastián de Rauquén | 2941 | 0 | 0 | Pendiente | DS19 |
| Batalla de Lircay II | 6567 | 5 | 5 | 149 | DS19 |
| Parque Bicentenario V | 6488 | 5 | 5 | 102 | DS19 |
| Brisas de Pencahue | 7310 | 6 | 4 | 103 | DS49 |
| Brisas de Loncomilla | 7877 | 7 | 6 | 279 | DS49 |
| Parque Bellavista III | 2695 | 2 | 2 | 15 | Inmobiliaria |
| Viñedos de Rauquén | 6913 | 6 | 2 | 31 | Inmobiliaria |
| Parque San Valentín II | 2309 | 2 | 2 | 38 | Inmobiliaria |

## Alcance y pendientes

- Los edificios tienen factores presupuestarios; no se suman como departamentos ni se extrae el conteo del nombre del archivo.
- Las coincidencias con Batalla usan el catálogo y los ratios históricos. No son una nueva validación de las hojas Batalla.
- El enlace de nombres ignora tildes y mayúsculas (Rauquen/Rauquén), conservando los nombres originales y rechazando nombres de proyecto ambiguos.
- Las notas y referencias bibliográficas heredadas del diccionario se conservan identificadas como no revalidadas.
- Las nueve clasificaciones oficiales están confirmadas. Las cantidades oficiales de departamentos o viviendas de Hacienda IV y Don Sebastián siguen pendientes.
- No editar el JSON generado: se reemplaza al reconstruir desde config/maestro/proyectos.json y las fuentes registradas.

## Tipologías residenciales sin contraste histórico coincidente

| Proyecto | Tipología | Factor observado | Estado |
| --- | --- | ---: | --- |
| Brisas de Pencahue | CASA PEUMO 100 UF | 1 | solo_presto |
| Brisas de Pencahue | CASA QUILLAY AMPLIADA | 1 | solo_presto |
| Brisas de Loncomilla | CASA PEUMO 80 UF AMPLIADA | 1 | solo_presto |
| Viñedos de Rauquén | CASA OTTAWA | 1 | solo_presto |
| Viñedos de Rauquén | CASA PEUMO | 1 | solo_presto |
| Viñedos de Rauquén | PAREO DUBLIN | 1 | solo_presto |
| Viñedos de Rauquén | PAREO TOLEDO II | 1 | solo_presto |

## Trazabilidad

maestro.json contiene hashes SHA-256 de las fuentes, hoja y rangos exactos de filas Excel por agrupación. Las claves derivan del ID de proyecto y etiquetas fuente; un cambio de etiqueta requiere revisar su correspondencia.

Cobertura: 9 proyectos, 159 agrupaciones presupuestarias o residenciales y 22 variables de Presto/Batalla.
