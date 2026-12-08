# Revisión de literatura para la parametrización de la simulación

## Propósito

Esta revisión determina si las 19 variables con parametrización pendiente están reconocidas en la literatura y qué parte de su definición puede respaldarse académicamente. Se distingue entre:

- **existencia conceptual:** la literatura utiliza o recomienda la variable;
- **regla estructural:** la literatura explica cómo se relaciona con otras variables;
- **valor numérico:** un estudio usa un valor, distribución o umbral en un caso particular;
- **transferibilidad:** existe evidencia suficiente para aplicar ese valor a Constructora e Inmobiliaria Independencia.

Un valor utilizado en un caso de estudio no se considera automáticamente transferible. La empresa indicó que sus bases operacionales son confidenciales y no estarán disponibles. La simulación se apoyará en Presto ya recibido, fuentes públicas chilenas y literatura; donde no haya parámetros numéricos comparables, se declararán valores hipotéticos de sensibilidad, no estimaciones de la empresa.

## Estudios del Data Brief revisados

| Estudio | Aporte comprobado | Uso correcto en este proyecto | Limitación |
| --- | --- | --- | --- |
| Castillo Rodríguez et al. (2022) | Revisa planificación, compras, recepción, almacenamiento, inventario y tecnologías de seguimiento de materiales. | Respalda el flujo general y la trazabilidad de movimientos. | Es una revisión panorámica; no entrega distribuciones aplicables a Independencia. |
| Ren, Anumba y Tah (2011) | Integra planificación, pedidos, recepción, almacenamiento, uso en obra y monitoreo mediante RFID. | Respalda identificadores, fechas de eventos, recepción, ubicación y uso del material. | Caso de una obra de suministro de agua; no permite trasladar frecuencias o tiempos a vivienda. |
| Stević y Merima (2021) | Usa código, cantidad, precio, valor anual y series de demanda; aplica ABC, XYZ y coeficiente de variación. | Respalda precio, valor de compra, demanda por período y variabilidad. | Sus cortes X/Y/Z y la estacionalidad corresponden a una bodega comercial específica. |
| Limbong et al. (2013) | Aplica MRP con presupuesto, análisis de precios, calendario de obra, inventario, necesidad por período, lead time, lotificación y fechas/cantidades de pedido. | Respalda la conexión presupuesto–actividad–período–pedido. | Trabaja solo con tres materiales y usa períodos de seis días; esa frecuencia no es universal. |
| Widhiawati et al. (2022) | Aplica MRP con cronograma, BOQ, duración, necesidad por período, costos de pedido y almacenamiento, lead time y cuatro técnicas de lotificación. | Respalda fechas, duración, cantidades periódicas, lead time y tamaño de pedido. | Supone un lead time de un día en su caso; no debe copiarse para Independencia. |
| Kar y Jha (2021) | Estudia datos de compras de 16 proyectos y clasifica materiales por lead time corto, medio y largo; relaciona lead time con precio unitario, valor de orden, valor del proyecto y capacidad del proveedor. | Respalda proveedor, precio, valor de orden, fechas y variación del plazo de abastecimiento. | El resumen accesible no entrega parámetros listos para simular la empresa. |
| Kurniawan y Triana (2025) | Integra EOQ, stock de seguridad y punto de reorden usando BOQ y curva S para siete materiales. | Respalda demanda, costo, cantidad de pedido, inventario de seguridad y momento de reorden como opciones futuras. | Es un caso pequeño y posterior al alcance actual; sus cantidades no se transfieren. |
| Güths et al. (2023) | Integra cotización, compras, presupuesto, gasto real y control de stock en una herramienta con dashboard. | Respalda la comparación trazable entre presupuesto, compra y bodega. | Describe una herramienta y un caso; no fija distribuciones de simulación. |

## Estudios adicionales incorporados

| Estudio | Razón para incorporarlo |
| --- | --- |
| Konior y Szóstak (2020), *The S-Curve as a Tool for Planning and Controlling of Construction Process* | Distingue progreso planificado y real, y utiliza observaciones periódicas para control de obra. |
| Chen et al. (2020), *Using look-ahead plans to improve material flow processes...* | Vincula necesidades de corto plazo, avance, aprobación del pedido, preparación, liberación, llegada a obra y desviaciones del plan. |
| Golkhoo y Moselhi (2019), *Optimized material management in construction using multi-layer perceptron* | Explicita el equilibrio entre compra, almacenamiento, oportunidad, pedido y costo de indisponibilidad en el calendario de entregas. |
| Vidalakis, Tookey y Sommerville (2013), *Demand uncertainty in construction supply chains* | Usa simulación de eventos discretos para estudiar incertidumbre de demanda, lead time y costos logísticos. |
| Zhu et al. (2016), *Construction Material Safety-Stock Determination Under Nonstationary Stochastic Demand and Random Supply Yield* | Respalda demanda no estacionaria, rendimiento aleatorio del suministro, balance de inventario, nivel de servicio y stock de seguridad variable en el tiempo. |
| Aritonang et al. (2016), simulación Monte Carlo de retrasos de abastecimiento | Respalda escenarios probabilísticos de demora por riesgos de suministro, control, proceso y demanda. |

## Evidencia chilena incorporada

Los estudios locales se usan para adaptar la estructura del proceso al contexto chileno. Sus resultados describen casos concretos y **no se transfieren como parámetros de Independencia**.

| Estudio chileno | Evidencia útil | Aplicación y alcance |
| --- | --- | --- |
| Soto Ravanal (2015), Universidad de Valparaíso, administración de materiales en PYMES de construcción | Organiza la administración en planeación, negociación, pedido, recepción, almacenamiento, uso, resurtido, pago y control. | Sustenta separar las etapas y registrar sus enlaces. No define distribuciones ni porcentajes para esta constructora. |
| Soto Muñoz (2020), Universidad de Valparaíso, gestión de materiales en PYMES | Adapta SCOR para representar la cadena de suministro, diagnosticar procesos e indicadores. | Sustenta mapear procesos y métricas en empresas chilenas. No estima plazos o inventarios de Independencia. |
| Cerón Zurita y Thiele Salgado (2012), UNAB, abastecimiento de Civil Works | Levanta solicitud y recepción, identifica etapas críticas y analiza la participación de proveedores. | Sustenta incluir proveedor, orden y recepción en la trazabilidad. Sus proveedores y tiempos son propios del caso. |
| Mejora del control de bodegas en obras de Constructora RVC, UNAB | Describe bodegas de adquisición y almacenamiento que abastecen las partidas de obras en Chile. | Sustenta modelar entradas, salidas y stock por material. No respalda las proporciones sintéticas de stock inicial o consumo. |
| Implementación de Last Planner en Servicio Médico Legal de Valparaíso, USM | Analiza avance físico/financiero y registra semanalmente actividades cumplidas y causas de incumplimiento. | Sustenta cortes de avance y separación entre programa y ejecución. No respalda los retrasos normales simulados actualmente. |
| Análisis técnico del Embalse Las Palmas, Universidad de Chile | Usa Carta Gantt, curva de avance programado y comparación con avance real, con ponderación y fechas de corte. | Sustenta comparar curvas con cronograma y progreso medido. Sus formas y valores no se copian a edificios de Independencia. |

En conjunto, estos casos chilenos cubren gestión de materiales, abastecimiento, bodegas y avance. No encontramos en ellos evidencia suficiente para importar los parámetros aleatorios actuales (por ejemplo, probabilidades de entrega parcial, rangos de días, porcentajes de stock o factores de cantidad) a la cartera de Independencia. Los estudios extranjeros se usan para respaldar mecanismos de incertidumbre, no para presentar sus cifras como chilenas.

La Cámara Chilena de la Construcción y el INE publican indicadores de cambios de precios por categorías de materiales. Se mantienen como contexto del mercado, pero no se aplican a las órdenes simuladas: la fecha base de los precios Presto no está identificada y no es correcto sumarles un cambio no comparable.

## Matriz de las 19 variables

La evaluación usa tres niveles:

- **Directo:** la variable aparece explícitamente o se calcula en los estudios.
- **Estructural:** la literatura exige el concepto, pero no define su forma concreta para este proyecto.
- **Sin valor transferible:** ningún valor numérico encontrado puede asumirse como propio de Independencia.

| Variable | Respaldo | Evidencia principal | Qué puede tomarse de la literatura | Cómo se definirá sin registros internos |
| --- | --- | --- | --- | --- |
| `actividad_nombre` | Directo | Limbong; Widhiawati; Chen et al. | Las necesidades se vinculan con actividades o paquetes de trabajo. | Mapeo real entre capítulos/partidas Presto y actividades Gantt. |
| `fecha_inicio_plan` | Directo | Widhiawati; Konior y Szóstak | El cronograma requiere inicio por actividad. | Fechas o regla sintética del escenario. |
| `fecha_fin_plan` | Directo | Widhiawati; Konior y Szóstak | El cronograma requiere término por actividad. | Fechas o regla sintética del escenario. |
| `duracion_plan_dias` | Directo | Widhiawati; literatura de programación | La duración conecta inicio, término y necesidad de materiales. | Calendario laboral y duración plausible por actividad. |
| `predecesoras` | Estructural | Chen et al.; literatura de programación y look-ahead | Las relaciones de precedencia organizan el flujo de actividades y materiales. | Red de precedencias de las actividades simuladas. |
| `peso_actividad` | Estructural | Widhiawati; Konior y Szóstak | El avance agregado necesita ponderación por costo, cantidad o producción. | Elegir una base de ponderación y comprobar que suma 1 por proyecto. |
| `fecha_corte` | Directo | Konior y Szóstak | El avance planificado y real se compara en cortes repetidos. | Frecuencia común: diaria, semanal o mensual. |
| `avance_programado_pct` | Directo | Konior y Szóstak; curva S | Puede derivarse del cronograma y de los pesos de actividad. | Forma de la curva por actividad y frecuencia de actualización. |
| `avance_observado_pct` | Directo | Konior y Szóstak; Data Brief | Debe registrarse separado del avance planificado y puede desviarse de él. | Distribución y magnitud de retrasos por escenario. |
| `proveedor_id` | Directo | Kar y Jha; Güths et al.; Ren et al. | El proveedor es una entidad necesaria para explicar plazos y trazabilidad. | Número de proveedores anónimos, capacidad y asignación de materiales. |
| `fecha_orden` | Directo | Limbong; Widhiawati; Chen et al. | MRP y look-ahead determinan cuándo liberar el pedido. | Anticipación respecto de la necesidad en cada escenario. |
| `cantidad_ordenada` | Directo | Limbong; Widhiawati; Kurniawan y Triana | Se relaciona con necesidad neta, inventario y regla de lotificación. | Regla descriptiva: compra macro, por período o mixta; redondeos de empaque. |
| `precio_unitario_compra` | Ancla de Presto en una orden simulada | Archivos Presto de la empresa | Permite valorizar las cantidades ordenadas con el precio presupuestario disponible. | No agregar variación aleatoria; comparar con precios efectivos solo si están disponibles y tienen fecha/unidad comparables. |
| `fecha_comprometida` | Directo | Kar y Jha; Chen et al. | Permite calcular el plazo prometido y comparar el plan de entrega. | Distribución del plazo comprometido por material/proveedor. |
| `fecha_recepcion` | Directo | Ren et al.; Kar y Jha; Chen et al. | Permite obtener lead time real y desviación frente a lo prometido. | Distribución de anticipos/retrasos y tratamiento de días no laborables. |
| `cantidad_recibida` | Directo | Ren et al.; Chen et al.; gestión de recepción | Debe conciliarse con la orden y puede organizarse en entregas. | Probabilidad y fracciones de entrega parcial o sobreentrega. |
| `fecha_movimiento` | Directo | Ren et al.; Castillo Rodríguez et al.; Güths et al. | La secuencia temporal permite reconstruir entradas, salidas y saldo. | Resolución real de los registros: fecha o fecha-hora. |
| `periodo` | Directo, valor no transferible | Limbong usa seis días; Widhiawati usa períodos del cronograma; Konior usa cortes periódicos | Toda comparación debe compartir una unidad temporal. | Elegir semana, quincena o mes según la resolución de avance y bodega. |
| `cantidad_presupuestada_periodo` | Directo | Limbong; Widhiawati | Se distribuye BOQ/presupuesto según el cronograma y se reconcilia con el total. | Método de distribución dentro de cada actividad y tratamiento de materiales compartidos. |

## Resultado de la revisión

Las 19 variables tienen respaldo conceptual después de incorporar literatura adicional y casos chilenos. Esto permite defender por qué forman parte de la trazabilidad. **No permite afirmar que los valores o las distribuciones del generador sean representativos de Independencia.** El respaldo de una variable no equivale al respaldo de su regla numérica, y un caso de una obra chilena tampoco se transfiere automáticamente a otra empresa, región o tipo de proyecto. Dado que los registros operacionales de la empresa son confidenciales, los valores no observables se mantendrán como sensibilidad hipotética y se comprobará la robustez de los resultados ante alternativas.

Los estudios sostienen con mayor fuerza estas relaciones:

1. El presupuesto o BOQ y el cronograma permiten construir necesidades de material por período.
2. Las órdenes, recepciones y movimientos son eventos diferentes y deben conservar fechas y cantidades separadas.
3. El lead time debe calcularse desde fechas y puede variar por material, valor de orden, proyecto y capacidad del proveedor.
4. El avance planificado y el observado deben mantenerse separados.
5. La demanda y el suministro pueden variar en el tiempo; por eso los escenarios y el análisis de sensibilidad son metodológicamente defendibles.
6. El stock debe reconciliar entradas, salidas y saldo; una salida de bodega solo puede tratarse como consumo cuando exista una regla trazable.

## Parámetros que las fuentes consultadas no permiten estimar

Estos componentes se mantendrán como escenarios de sensibilidad documentados; no se presentarán como parámetros estimados de Independencia:

- calendario laboral de las obras;
- correspondencia entre partidas Presto y actividades de la carta Gantt;
- duración real de actividades y base usada para ponderar avance;
- periodicidad real de informes de avance y movimientos de bodega;
- cantidad, capacidad y especialización de proveedores;
- distribución de plazos prometidos y reales;
- frecuencia de entregas parciales, devoluciones, transferencias y ajustes;
- saldo inicial y política operativa cuando no hay inventario suficiente;
- relación entre precios de Presto y precios efectivos de compra, si se dispone de observaciones comparables;
- porcentaje de salidas de bodega que puede vincularse a una actividad y considerarse consumo proxy.

## Regla para la siguiente etapa

Cada parámetro se clasificará como uno de estos cuatro tipos:

1. **Dato empresarial disponible:** Presto y las confirmaciones que ya fueron recibidas y autorizadas para el proyecto.
2. **Derivado:** calculado mediante una regla reproducible desde los datos disponibles o desde registros simulados, manteniendo su origen.
3. **Referencia pública chilena:** serie o caso de una fuente abierta, usada solo para lo que mide y con sus diferencias de contexto documentadas.
4. **Escenario de sensibilidad:** valor hipotético cuando no existe dato público comparable; se informa unidad, rango y regla de elección. No se presenta como comportamiento observado ni se le asigna probabilidad de ocurrencia sin evidencia.

No se copiarán cifras de los casos de estudio como si fueran parámetros de Independencia. Los valores de artículos y series públicas solo podrán usarse para plantear rangos de sensibilidad y deberán mostrar fuente, contexto original y comparabilidad. La simulación no depende de solicitar registros confidenciales: lo que no pueda parametrizarse con evidencia pública se declarará hipotético y se examinará mediante análisis de sensibilidad.

## Referencias verificadas

- Castillo Rodríguez, R., Domínguez Lepe, J. A. y Jiménez Torrez, L. F. (2022). [Situación actual de la gestión de materiales de construcción en el ámbito internacional](https://doi.org/10.7764/ric.00020.21).
- Ren, Z., Anumba, C. J. y Tah, J. (2011). [RFID-facilitated construction materials management](https://doi.org/10.1016/j.aei.2010.02.002).
- Stević, Ž. y Merima, B. (2021). [ABC/XYZ Inventory Management Model in a Construction Material Warehouse](https://doi.org/10.17093/alphanumeric.1052034).
- Limbong, I., Tarore, H., Tjakra, J. y Walangitan, D. R. O. (2013). [Manajemen pengadaan material bangunan dengan menggunakan metode MRP](https://ejournal.unsrat.ac.id/index.php/jss/article/view/1434).
- Widhiawati, I. A. R., Dewi, A. A. D. P. y Sangkara, K. A. (2022). [Analisis perencanaan persediaan material proyek dengan metode MRP](https://doi.org/10.24843/jits.2022.v26.i01.p09).
- Kar, S. y Jha, K. N. (2021). [Investigation into Lead Time of Construction Materials and Influencing Factors](https://doi.org/10.1061/(ASCE)CO.1943-7862.0001998).
- Kurniawan, W. C. y Triana, M. I. (2025). [Analysis of Material Inventory Control Management...](https://doi.org/10.56127/ijst.v4i3.2381).
- Güths, G. L. et al. (2023). [Modelo de gestão de suprimentos no canteiro de obras associado a uma ferramenta computacional](https://doi.org/10.46421/sibragec.v13i00.2600).
- Konior, J. y Szóstak, M. (2020). [The S-Curve as a Tool for Planning and Controlling of Construction Process](https://doi.org/10.3390/app10062071).
- Chen, Q., Adey, B. T., Haas, C. y Hall, D. M. (2020). [Using look-ahead plans to improve material flow processes...](https://doi.org/10.1108/CI-11-2019-0133).
- Golkhoo, F. y Moselhi, O. (2019). [Optimized material management in construction using multi-layer perceptron](https://doi.org/10.1139/cjce-2018-0149).
- Vidalakis, C., Tookey, J. E. y Sommerville, J. (2013). [Demand uncertainty in construction supply chains: a discrete event simulation study](https://doi.org/10.1057/jors.2012.156).
- Zhu, Z. et al. (2016). [Construction Material Safety-Stock Determination Under Nonstationary Stochastic Demand and Random Supply Yield](https://doi.org/10.1109/TEM.2016.2536146).
- Aritonang, A. et al. (2016). [Simulación Monte Carlo del retraso en la adquisición de acero de refuerzo](https://ejournal3.undip.ac.id/index.php/jkts/article/view/12457).
- Soto Ravanal, C. (2015). [Evaluación de la administración de materiales en PYMES de construcción en la región de Valparaíso](https://repositoriobibliotecas.uv.cl/items/a5524edd-2797-455a-87d2-670e026696b4). Universidad de Valparaíso.
- Soto Muñoz, D. (2020). [Propuesta de modelo para la gestión de materiales en PYMES de la construcción](https://repositoriobibliotecas.uv.cl/items/6f6dc5ba-f03f-4495-b4b1-947963e76b7e/full). Universidad de Valparaíso.
- Cerón Zurita, T. y Thiele Salgado, C. (2012). [Propuesta de mejora en el proceso de abastecimiento de materiales para la constructora Civil Works](https://repositorio.unab.cl/items/f7eac770-94e9-426e-a4a6-08a0306f590a). Universidad Andrés Bello.
- [Mejora para sistema de control de materiales en bodegas de obras en construcción](https://repositorio.unab.cl/items/41a1ef73-97f0-48ef-887d-50f2eece28e3). Universidad Andrés Bello.
- [Implementación de sistema Last Planner para control de avance en obra: Servicio Médico Legal, Valparaíso](https://repositorio.usm.cl/entities/tesis/53f26328-0ae4-4514-ad16-d8b0eedfe628). Universidad Técnica Federico Santa María.
- [Análisis técnico de la construcción del proyecto Embalse Las Palmas según metodologías de control basadas en Project Management](https://repositorio.uchile.cl/bitstream/handle/2250/196758/Analisis-tecnico-de-la-construccion-del-proyecto-Embalse-Las-Palmas-segun-metodologias-de-control-en-base-a-conceptos-del-Project-Management.pdf?isAllowed=y&sequence=1). Universidad de Chile.
- Morris, T. P., White, I. R. y Crowther, M. J. (2019). [Using simulation studies to evaluate statistical methods](https://doi.org/10.1002/sim.8086).
- Ng, T. S. T., Fang, Y. y Ugwu, O. O. (2008). [Modelling construction material logistics system with stochastic Petri nets](https://doi.org/10.1108/14714170810846512).
- Walsh, K. D. et al. (2004). [Strategic Positioning of Inventory to Match Demand in a Capital Projects Supply Chain](https://doi.org/10.1061/%28ASCE%290733-9364%282004%29130%3A6%28818%29).
