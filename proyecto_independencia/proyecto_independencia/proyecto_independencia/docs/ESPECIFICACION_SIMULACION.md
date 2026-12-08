# Especificación de bases, variables y reglas de simulación

## Propósito y alcance

Este documento define las bases simuladas y el flujo analítico vigente del Data Brief. Las bases sintéticas se generan en `data/simulated`, separadas de las fuentes originales. El dashboard realiza EDA, comparaciones estadísticas y una regresión lineal múltiple como demostración metodológica con esos datos; sus resultados no son estimaciones del comportamiento real de Constructora Independencia ni recomendaciones automáticas de compra.

La pregunta estadística que organiza el análisis es: **¿Qué variables disponibles presentan asociación con el consumo observado de materiales en los proyectos analizados?** En la regresión vigente, la respuesta es `consumo_pct_requerimiento`: consumo analítico del período dividido por el requerimiento total y expresado como porcentaje. En esta demostración, el consumo analítico se construye con datos simulados; no es una medición física directa de la empresa.

La pregunta complementaria es: **¿Existen diferencias estadísticamente significativas entre las cantidades presupuestadas, compradas y observadas de los materiales?** La aplicación compara cantidades relacionadas por proyecto, material y unidad mediante Friedman y comparaciones pareadas de Wilcoxon con ajuste de Holm. Estos contrastes muestran el procedimiento sobre la base simulada y no prueban diferencias en la operación real.

El alcance comprometido corresponde a:

1. Integrar y homologar registros.
2. Evaluar stock y consumo.
3. Vincular materiales con programación y avance.

La etapa 03 incluye regresión lineal múltiple y un MRP inicial que organiza requerimientos brutos por período según presupuesto y programación. No constituye una política de compra ni un MRP integral con inventario, stock de seguridad y liberación de órdenes. Priorizar materiales y decidir cuándo o cuánto comprar quedan fuera de la conclusión empírica de esta demostración.

## Arquitectura de información

| Base | Origen | Una fila representa | Papel en la trazabilidad |
| --- | --- | --- | --- |
| Maestro y presupuesto | Real recibida | Recurso dentro de partida, tipología y proyecto | Ancla de códigos, unidades, cantidades e importes de referencia |
| Programación de obra | Simulada por base prometida | Actividad programada | Carta Gantt: fechas, duración, dependencias y peso |
| Avance de obra | Simulada por base prometida | Medición de actividad en fecha de corte | Separa ejecución observada simulada del programa |
| Órdenes de compra | Simulada por base prometida | Material en una línea de orden | Cantidad, precio, proveedor y fechas de la orden |
| Recepciones | Simulada y separada para trazabilidad | Entrega de una línea de orden | Entregas parciales y lead time |
| Movimientos de bodega | Simulada por base prometida | Movimiento de material en fecha y bodega | Entradas, salidas, devoluciones, transferencias, ajustes y stock |
| Consumo analítico | Derivada simulada | Material-partida-tipología-proyecto-período | Medida común para comparar avance, presupuesto, compras y salida elegible |

La carta Gantt es útil porque permite representar el momento previsto de cada actividad. Se mantienen dos bases porque programación y ejecución no son equivalentes. Si la fuente real futura contiene ambos aspectos en el mismo archivo, se adaptará la ingestión, conservando la separación conceptual.

Los movimientos de bodega permanecen en una base distinta. Una Gantt describe actividades y tiempo; una bitácora de bodega describe eventos de inventario. Pueden compartir actividades y fechas, pero tienen granularidades y reglas distintas.

## Matriz de variables

El detalle ejecutable está en `config/simulacion/variables.json`. Las familias principales son:

| Familia | Variables centrales | Origen | Uso en el EDA |
| --- | --- | --- | --- |
| Claves comunes | proyecto, material, partida, tipología, actividad y unidad | Maestro real y claves simuladas | Cobertura, cruces, faltantes y duplicados |
| Programación | inicio y fin previstos, duración, predecesoras y peso | Simulada | Carta Gantt, secuencia y avance programado |
| Avance | fecha de corte, avance programado y observado | Derivada y simulada | Curvas, retrasos y pregunta principal |
| Compras | orden, proveedor, fecha, cantidad, precio, valor y compromiso | Simulada con anclas reales cuando corresponda | Anticipación, cantidades y valores |
| Recepciones | fecha, cantidad y lead time | Simulada y derivada | Entregas parciales, plazos y cumplimiento |
| Bodega | tipo y fecha de movimiento, cantidad y saldo | Simulada y derivada | Flujos, disponibilidad y calidad del registro |
| Consumo | salida elegible, cantidad por período y cobertura | Derivada simulada | Preguntas principal y complementaria |
| Demanda | promedio y variabilidad | Derivada | Descripción; posible clasificación posterior |
| Costos de inventario y capacidad del proveedor | costo de pedido, almacenamiento y capacidad | Supuesto externo condicional | Se excluyen de la primera simulación hasta definir unidad y fuente |

### Decisiones de diseño

- `lead_time_dias` se deriva de fecha de orden y fecha de recepción; no se simula como una tercera variable independiente.
- `valor_orden` se deriva de cantidad por precio, conservando moneda y redondeo.
- El avance observado no se genera desde el consumo. Ambos pueden compartir una relación plausible con la actividad y el tiempo, pero deben conservar variación propia para evitar una relación circular perfecta.
- La necesidad presupuestada por período distribuye una cantidad real de referencia en el tiempo y debe reconciliar con su total.
- Una salida de bodega no es automáticamente consumo. Se crea un proxy analítico solo cuando la salida puede vincularse a una actividad y no corresponde a transferencia, devolución o ajuste.
- El consumo proxy siempre se acompaña por su cobertura. Esto evita que una fracción trazable se presente como consumo total.
- Las siete tipologías disponibles solo en Presto siguen visibles con ese estado; la simulación no las convierte en contrastadas.
- Las clasificaciones de Hacienda IV (`Inmobiliaria`) y Don Sebastián (`DS19`) fueron confirmadas por correo de la constructora el 2026-10-21. Sus cantidades oficiales de departamentos o viviendas siguen pendientes; la simulación no debe inferirlas desde nombres de archivos ni factores de partidas.

## Fichas breves para la pestaña “Metodología de simulación”

Las fichas de `config/simulacion/reglas.json` incluyen texto sencillo, verificación, fundamento y limitación. En el dashboard pueden mostrarse como tarjetas desplegables.

| Ficha | Qué explicará al usuario | Verificación principal |
| --- | --- | --- |
| Identidad y trazabilidad | Cómo se conectan proyecto, material, partida, tipología y fecha | Claves sin duplicados ni referencias huérfanas |
| Unidades comparables | Por qué no se suman cantidades con unidades distintas | Unidad canónica o conversión documentada |
| Gantt y avance | Diferencia entre plan y ejecución | Curvas separadas, válidas y no decrecientes |
| Independencia avance-consumo | Por qué el consumo no genera directamente el avance | Revisión de dependencias del generador |
| Compra, recepción y entrada | Por qué son eventos distintos | Orden temporal y enlaces completos |
| Recepciones parciales | Cómo se concilian con la orden | Suma recibida frente a cantidad ordenada |
| Ecuación de inventario | Cómo se reconstruye el saldo | Conciliación movimiento a movimiento |
| Transferencias | Por qué no son consumo | Salida y entrada balanceadas |
| Consumo proxy | Qué salidas pueden representar uso | Regla de elegibilidad y cobertura |
| Fechas comparables | Qué período y fecha de corte usa cada comparación | Mismo alcance temporal y acumulación |
| Reconciliación presupuestaria | Cómo se distribuye un total real en el tiempo | Suma por períodos igual al total incluido |
| Parámetros | Qué valores fueron elegidos para simular | Inventario de parámetros, escenarios y semilla |
| Origen de datos | Qué es real, simulado, derivado o supuesto | Etiqueta visible en datos, EDA y dashboard |
| Alcance de modelos | Qué métodos podrían usarse después | Ausencia de modelos ajustados o recomendaciones |

## Parámetros exploratorios y calibración pendiente

Los estudios chilenos e internacionales revisados respaldan procesos y relaciones relevantes, pero no proporcionan parámetros numéricos transferibles directamente a Independencia. Como la empresa indicó que sus registros operacionales son confidenciales, el diseño no depende de solicitarlos. Las distribuciones y cifras de `config/simulacion/escenarios.json` son **parámetros exploratorios de sensibilidad** para demostrar el flujo y comparar escenarios; no son estimaciones, datos observados ni valores extraídos directamente de papers. Presto y fuentes públicas chilenas proporcionan las anclas disponibles; los parámetros restantes se declaran hipotéticos. La revisión base se encuentra en `docs/RESPALDO_SIMULACION_Y_ADAPTACION_CHILE.md` y el análisis variable por variable en `docs/REVISION_LITERATURA_PARAMETRIZACION.md`.

Las reglas sintéticas vigentes incluyen las decisiones siguientes y deben sustituirse o recalibrarse cuando se cuente con fuentes apropiadas:

La revisión variable por variable, la distinción entre respaldo conceptual y valores transferibles, y las fuentes adicionales se encuentran en `docs/REVISION_LITERATURA_PARAMETRIZACION.md`.

- proyectos y tipologías incluidos en la primera corrida;
- horizonte temporal y frecuencia de corte;
- calendario laboral;
- mapeo entre partidas y actividades de Gantt;
- forma de la curva de avance programado por actividad;
- escenarios de retraso y variación del avance;
- número y características anónimas de proveedores;
- distribución de plazos comprometidos y reales;
- reglas de compras macro y por avance usadas solo como escenarios descriptivos;
- entregas parciales, devoluciones, transferencias y ajustes;
- saldo inicial de bodega y política para evitar stock negativo;
- precio unitario de compra anclado al precio de referencia Presto, sin variación aleatoria;
- criterio y cobertura para que una salida sea consumo proxy;
- semilla aleatoria y número de réplicas o escenarios, aunque el EDA principal use una base identificada.

Cada parámetro deberá tener nombre, valor, unidad, escenario, rango permitido, justificación, fuente y estado de aprobación. Ningún parámetro pendiente puede quedar oculto dentro del código. Los casos extranjeros orientan mecanismos, no cifras locales; los casos chilenos citados tampoco son automáticamente transferibles a otra empresa u obra.

El inventario operativo se encuentra en `config/simulacion/parametros.json` y aplica esta prioridad:

1. datos empresariales ya disponibles y confirmaciones autorizadas;
2. variables derivadas mediante reglas reproducibles;
3. referencias públicas chilenas cuando midan la variable pertinente; y
4. escenarios hipotéticos de sensibilidad cuando no exista un dato disponible o una referencia pública comparable. No se les asigna probabilidad de ocurrencia.

La versión 2 registra 20 parámetros. Conserva como datos empresariales el universo de nueve proyectos, las siete obras con conteo residencial interno observable y las columnas cuantitativas de Presto. Las cartas Gantt, órdenes, recepciones y movimientos de bodega no se utilizan como observaciones empresariales en esta simulación. Sus reemplazos sintéticos se identifican por origen y se interpretan como escenarios exploratorios, nunca como cifras observadas de la empresa.

### Orden de respaldo para la siguiente versión

Antes de generar nuevamente las bases, se aplicará esta prioridad a cada regla:

1. **Derivar lo que sí está en Presto.** Los códigos, unidades, cantidades, precios e importes de referencia se conservan; no se alteran para crear variación artificial. Los totales presupuestados por período deben sumar exactamente la cantidad de origen incluida.
2. **Conservar el precio de referencia disponible.** El precio unitario de las órdenes simuladas copia el campo de Presto; no se le aplica variación aleatoria. El cruce exploratorio con el IPMIC no se aplica al generador, porque no se ha establecido una fecha monetaria comparable para los precios Presto.
3. **Mantener como escenarios las variables sin referencia numérica comparable.** No hay una cifra pública chilena identificada para los plazos de proveedores de estos proyectos, frecuencia de entregas parciales, stock inicial o calidad del enlace entre salida y actividad. Esos mecanismos pueden simularse para ejercitar la trazabilidad, pero sus valores deben quedar como sensibilidades hipotéticas, sin asignarles probabilidades empresariales.
4. **Retirar multiplicadores que no representan un fenómeno observado.** La recomendación inicial para revisión es usar stock inicial cero como condición de inicio y tomar la cantidad de compra base igual a la necesidad bruta de Presto. Los aumentos de compra y reducciones del consumo total no se mantienen como valores centrales sin una fuente que mida excedentes, pérdidas o compras efectivas.
5. **Separar evidencia de escenario.** Los casos chilenos y papers respaldan qué eventos, variables y vínculos representar; no validan automáticamente la forma normal, uniforme o seno ni los números usados en el generador.

El cruce revisado se encuentra en `config/simulacion/cruce_presto_ipmic.csv`: contiene 1.777 claves Presto, de las cuales 126 son candidatas claras, 271 ambiguas y 1.380 no tienen correspondencia identificable. Los percentiles 10, 50 y 90 de 44 cambios mensuales por grupo se conservan solo para las candidatas claras. Son descriptivos de series IPMIC y todavía no están activos en la generación.

El generador conserva los precios de referencia Presto y ya no les aplica variación aleatoria. Los otros parámetros que carecen de cifras públicas comparables continúan como sensibilidades hipotéticas.

## EDA previsto

El EDA se organizará de acuerdo con las preguntas y el alcance del Data Brief:

1. **Integración:** cobertura por fuente, claves sin correspondencia, unidades, faltantes, duplicados y estado Presto-Batalla.
2. **Stock y consumo:** movimientos, saldo reconstruido, cobertura del consumo proxy y evolución temporal.
3. **Comparación de cantidades:** presupuestada, ordenada, recibida y observada proxy, usando igual unidad, alcance y período.
4. **Material y avance:** curvas de avance, consumo por período y matriz material-partida-tipología-momento.
5. **Diagnóstico:** trazabilidad completa, parcial o insuficiente y variables pendientes para etapas posteriores.

Los gráficos y estadísticas deberán indicar que las bases operacionales son simuladas. Cuando un patrón sea consecuencia directa de una regla de simulación, se explicará como comportamiento del escenario y no como hallazgo empírico.

## Análisis y métodos según el alcance vigente

El dashboard integra el EDA y dos análisis estadísticos: comparación de cantidades relacionadas y regresión lineal múltiple. La selección ofrece Forward, Backward y Stepwise con AIC después de revisar el universo candidato en el EDA. Los predictores y coeficientes que resulten dependen del método y los filtros elegidos.

| Componente | Estado y método | Qué responde o aporta | Alcance de lectura |
| --- | --- | --- | --- |
| Comparación de cantidades | Implementada: Friedman y pruebas pareadas de Wilcoxon con ajuste de Holm. | Evalúa diferencias entre cantidades presupuestadas, compradas y observadas para grupos comparables. | Los p-valores describen la base simulada; no son evidencia de diferencias en la empresa. |
| Regresión lineal múltiple | Implementada: el usuario elige Forward, Backward o Stepwise; AIC guía la selección dentro del entrenamiento temporal. | Estudia asociaciones entre los predictores elegibles y `consumo_pct_requerimiento`. | La respuesta es una proporción analítica construida con datos simulados; los resultados no se interpretan causalmente ni como estimaciones empresariales. |
| MRP inicial | Implementado como requerimiento bruto por material y período, derivado de presupuesto y programación. | Ordena la necesidad bruta a través del tiempo. | No calcula necesidades netas ni define lotes, stock de seguridad o liberación de órdenes. |
| ABC-XYZ, EOQ, ROP y stock de seguridad | Alternativas de etapas posteriores, no ejecutadas en este dashboard. | Podrían apoyar priorización y políticas de reposición si se cumplen sus requisitos de datos. | No forman parte de los resultados actuales. |

## Respaldo y límites de la literatura

El informe del Data Brief identifica los siguientes aportes:

- Ren, Anumba y Tah (2011): integración de planificación, inventario, uso y control.
- Castillo Rodríguez et al. (2022): gestión de materiales, almacenamiento e inventario.
- Güths et al. (2023): integración de compras, presupuesto y stock con apoyo computacional y dashboard.
- Limbong et al. (2013) y Widhiawati et al. (2022): MRP y necesidades vinculadas con programación.
- Kar y Jha (2021): variables de compras y lead time y uso de regresión en ese contexto.
- Stević y Merima (2021): clasificación ABC-XYZ.
- Kurniawan y Triana (2025): EOQ, ROP y stock de seguridad.

Estas referencias justifican la inclusión o discusión de variables y métodos. No justifican por sí solas distribuciones, probabilidades o valores numéricos para Constructora Independencia. Esos valores serán supuestos de simulación hasta contar con datos internos y deberán presentarse como tales.

## Criterio de término de esta especificación

La especificación queda lista para programar cuando todos los parámetros necesarios para la primera corrida tengan valor, unidad, escenario y justificación; las claves entre bases sean completas; y se apruebe la frecuencia temporal compatible con Gantt, compras y bodega. Hasta entonces, el validador comprueba la estructura documental, no la calibración numérica.
