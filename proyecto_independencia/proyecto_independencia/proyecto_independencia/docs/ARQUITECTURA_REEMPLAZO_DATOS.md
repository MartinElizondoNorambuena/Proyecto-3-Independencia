# Arquitectura para reemplazar datos simulados por datos reales

## Principio

La simulación reproduce el esquema analítico esperado, no pretende reproducir el comportamiento histórico desconocido de Constructora e Inmobiliaria Independencia. Las fuentes se mantienen separadas:

- `data/raw`: archivos originales de la empresa, solo lectura;
- `data/interim` y `data/processed`: productos derivados de fuentes reales;
- `data/simulated`: bases creadas para preparar la trazabilidad y el EDA.

## Anclas reales utilizadas

El generador toma del consolidado Presto los proyectos, capítulos, subcapítulos, códigos de material, descripciones, unidades, cantidades, precios e importes. `maestro_presupuesto.csv` conserva la etiqueta `real_empresa_presto`.

Las actividades se construyen desde `Capitulo` y `Capitulos`. Esa correspondencia es provisional hasta recibir la carta Gantt. Los ocho materiales con mayor importe dentro de cada actividad se incluyen para producir una base suficientemente amplia sin replicar filas redundantes.

## Componentes simulados

Se generan tres escenarios reproducibles:

- favorable;
- base;
- adverso.

Cada escenario produce avance, órdenes de compra, recepciones, movimientos de bodega y consumo analítico. Los parámetros numéricos están en `config/simulacion/escenarios.json` y son supuestos de sensibilidad. No representan estimaciones empresariales.

Cada registro operativo incluye:

- `origen_registro`;
- `escenario_id`;
- `ejecucion_id`;
- `semilla`.

El manifiesto `data/simulated/manifest.json` registra la ejecución y el número de filas por archivo.

## Sustitución futura

Cuando llegue una fuente real, se deberá:

1. conservar el archivo original en `data/raw`;
2. crear un adaptador que transforme sus nombres y claves al esquema canónico;
3. validar claves, fechas, unidades, duplicados y reconciliaciones;
4. cambiar `origen_registro` a `real_empresa`;
5. ejecutar el mismo EDA sobre la base canónica;
6. retirar del análisis principal la tabla simulada equivalente, conservándola solo como escenario metodológico.

El reemplazo se hará por base. La llegada de órdenes de compra reales, por ejemplo, no obliga a descartar inmediatamente la Gantt simulada si esa fuente continúa pendiente. El dashboard deberá mostrar la procedencia de cada módulo.

## Límites de interpretación

- Los patrones de retraso, compra y consumo son consecuencia de las reglas elegidas; el precio unitario de las órdenes conserva la referencia Presto.
- No se realizarán pruebas de significancia para presentar los escenarios como evidencia de la empresa.
- No se ajustan ni comparan modelos en esta etapa.
- Las cantidades de Hacienda IV y Don Sebastián no se infieren de los nombres de sus archivos.
