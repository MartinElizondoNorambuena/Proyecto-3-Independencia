# Especificación funcional inicial del dashboard Shiny

> Estado del documento: esta especificación se redactó antes de la implementación integrada y se conserva como antecedente. La aplicación vigente es `../dashboard_unico.R`; sus funciones actuales se describen en `DASHBOARD_EJECUCION.md`.

## Propósito

El diseño inicial proponía explorar avance de obra, presupuesto, compras, recepciones, bodega y consumo. La aplicación integrada vigente usa datos empresariales disponibles y bases simuladas identificadas por origen; incluye EDA, comparación de cantidades relacionadas y regresión lineal múltiple configurable. Los resultados de comparaciones y regresión con datos simulados son demostraciones metodológicas.

## Filtros en cascada

```mermaid
flowchart LR
    E[Escenario] --> C[Tipo de proyecto]
    C -->|DS19| P1[Proyectos DS19]
    C -->|DS49| P2[Proyectos DS49]
    C -->|DS01| V[Sin proyectos actuales]
    C -->|Inmobiliaria| P3[Proyectos inmobiliarios]
    P1 --> D[Periodo y detalle]
    P2 --> D
    P3 --> D
```

El filtro **Tipo de proyecto** tendrá `Todas`, `DS19`, `DS49`, `DS01` e `Inmobiliaria`. El selector **Proyecto** responderá así:

- `Todas`: nueve proyectos y la opción `Todos los proyectos`.
- Clasificación representada: solo sus proyectos y `Todos los proyectos de esta clasificación`.
- `DS01`: selector desactivado y mensaje “No hay proyectos DS01 en la entrega actual”.
- Al cambiar la clasificación se restablece el proyecto para evitar filtros incompatibles.

El escenario inicial será `base`. Escenario, clasificación y proyecto se conservarán al cambiar de pestaña. El periodo aparecerá en vistas temporales.

## Pantallas

### Resumen ejecutivo

Responde **¿cuál es la situación general del alcance seleccionado?** Mostrará proyectos, presupuesto de referencia, compra/presupuesto, consumo proxy/presupuesto, lead time y salidas trazables. Debajo incluirá presupuesto por proyecto y comparación monetaria de presupuesto, compras y proxy.

### Proyectos y avance

Responde **¿cómo cambian avance, retraso y consumo entre proyectos?** Incluirá curva de avance programado y observado, consumo proxy por periodo, tabla comparativa y mapa de calor de lead time. Con todos los proyectos seleccionados mostrará comparación y no una superposición de líneas.

### Compras y bodega

Responde **¿qué tan completo es el flujo presupuesto → compra → recepción → bodega → consumo proxy?** Mostrará cobertura de cada enlace, lead time, entregas parciales, salidas asociadas a actividades y tablas descargables.

### Materiales y tipologías

Responde **¿dónde se concentran el valor y las diferencias?** Mostrará Pareto de materiales, razones por material y tablas de actividades y tipologías. Las cantidades solo se compararán dentro de la misma unidad; los agregados usarán valores monetarios de referencia.

### Calidad y metodología

Mostrará inventario, duplicados, nulos, controles, cobertura y reglas de simulación. Incluirá la definición: **N Viv. representa el número de viviendas según criterio interno de Constructora Independencia; un pareo completo cuenta como una unidad y cada departamento como una vivienda.**

### Análisis estadísticos de la aplicación integrada

La aplicación vigente ejecuta comparaciones de cantidades mediante Friedman y comparaciones pareadas de Wilcoxon con ajuste de Holm. También ofrece regresión lineal múltiple, con selección configurable Forward, Backward o Stepwise según AIC después del EDA. La respuesta modelada es el consumo analítico del período como porcentaje del requerimiento total y se construye con datos simulados. El MRP inicial organiza requerimientos brutos por período a partir del presupuesto y la programación.

## Diseño visual

- Fondo claro, tarjetas blancas y alto contraste.
- Verde para favorable, azul para base y naranja rojizo para adverso.
- Colores estables para DS19, DS49, DS01 e Inmobiliaria.
- Menú lateral breve con iconos y texto.
- Máximo de seis indicadores principales por fila.
- Una pregunta visible sobre cada bloque de gráficos.
- Tooltips con definición, fórmula, fuente y advertencia de simulación.
- Diseño adaptable a computador y proyector.
- El color nunca será la única forma de interpretar un estado.

## Arquitectura

```text
dashboard/
├── app.R
├── R/
│   ├── cargar_datos.R
│   ├── filtros_globales.R
│   ├── mod_resumen.R
│   ├── mod_proyectos.R
│   ├── mod_compras_bodega.R
│   ├── mod_materiales.R
│   ├── mod_calidad.R
│   └── mod_modelos.R
└── www/
    └── styles.css
```

La aplicación leerá `data/processed/eda_simulacion` y `data/processed/eda_detallado`, nunca directamente `data/raw`.

## Criterios de aceptación

1. La clasificación actualiza correctamente los proyectos.
2. DS01 muestra un estado vacío comprensible y no produce errores.
3. Los filtros se conservan al cambiar de pestaña.
4. Cada tarjeta coincide con los CSV bajo el mismo filtro.
5. No se mezclan cantidades con unidades diferentes.
6. Todas las pantallas indican que los datos son simulados.
7. Las tablas se pueden descargar con los filtros aplicados.
8. La aplicación integrada ejecuta la selección y regresión descritas en este antecedente actualizado; esta lista corresponde al diseño inicial y no define el comportamiento vigente.
