# Pendientes del proyecto

Actualizado: 2 de diciembre de 2026. Para el estado vigente, consultar las entradas finales; las anteriores conservan la secuencia de trabajo.

## Base de trabajo acordada

- Dashboard de referencia: `dashboard_u3Final.R`, entregado por el usuario. Conservar su estructura, hilo conductor, gráficos y subpestañas de casas y edificios durante los ajustes puntuales.
- Pregunta aceptada: «¿Qué variables disponibles presentan asociación con el consumo de materiales en los proyectos analizados?».
- Revisar todas las candidatas disponibles con criterios documentados. La selección de variables se trabajará después de cerrar la preparación y el respaldo de los datos.
- Conservar los precios de referencia de Presto. Mantener los escenarios como ejercicios de sensibilidad, diferenciándolos de reglas o parámetros extraídos de estudios.
- Los archivos empresariales originales de `data/raw` se conservan intactos.

## Trabajo completado

- [x] Inventario de 47 variables candidatas y revisión de su construcción y procedencia. Documento: `INVENTARIO_PREDICTORES_EDA.md`.
- [x] Corrección de la unión temporal para conservar las compras anteriores al inicio planificado. Se comprobó en R que las 43.866 filas con compras positivas permanecen en la integración.
- [x] Recuperación de partidas desde Presto: 9.583 registros del maestro con correspondencia única y trazabilidad de 5.039 agregados con varias partidas. Documento: `REVISION_PARTIDAS_PRESTO.md`.
- [x] Regeneración anterior `SIM-20261130-v3`, eliminando la variación aleatoria del precio de compra. Esta ejecución **no completa** el respaldo bibliográfico de las reglas ni su adaptación al contexto chileno.

## Orden de pendientes

### 1. Completar el respaldo de las reglas actuales de simulación

- [ ] Contrastar `src/simulacion/generar_bases.py` y `config/simulacion/escenarios.json` con las fuentes citadas en `MATRIZ_RESPALDO_REGLAS_SIMULACION.md`.
- [ ] Revisar programación y avance: construcción de actividades, duraciones, calendario, curvas de avance y retrasos.
- [ ] Revisar compras y recepciones: momento y cantidad de compra, plazos, probabilidad de entrega parcial y fracciones entregadas.
- [ ] Revisar bodega y consumo: stock inicial, entradas, salidas, saldos, distribución semanal de requerimientos y cobertura del consumo estimado.
- [ ] Para cada regla, registrar fuente verificable y ubicación dentro del estudio; qué respalda exactamente; qué sigue siendo una elección de diseño; y si corresponde conservarla, ajustarla o mantenerla como sensibilidad.
- [ ] Priorizar evidencia chilena cuando exista. Para estudios extranjeros, explicar qué elementos son transferibles y qué ajustes tienen respaldo. No atribuir una calibración chilena a valores elegidos internamente.

**Primer entregable:** ampliar la matriz existente con las columnas «regla implementada», «fuente y ubicación», «alcance del respaldo», «aplicación al contexto del proyecto» y «decisión propuesta». No basta con que el artículo trate el mismo tema.

### 2. Acordar los cambios concretos que resulten de esa revisión

- [ ] Presentar las reglas que conviene conservar o modificar y el motivo de cada decisión.
- [ ] Precisar qué parámetros seguirán siendo sensibilidades y cuáles pueden justificarse con datos empresariales o literatura.
- [ ] Mostrar los archivos y resultados afectados antes de aplicar cambios al generador.

### 3. Aplicar las reglas acordadas y actualizar los datos cuando corresponda

- [ ] Si cambian reglas de generación, conservar la ejecución anterior y regenerar las mismas bases existentes con configuración y semilla registradas. Si solo cambia documentación, no regenerar por ese motivo.
- [ ] Recalcular los resúmenes del EDA y comprobar conciliación de cantidades, saldos, fechas, claves y unidades.
- [ ] Comprobar que se mantienen la recuperación de partidas, la trazabilidad de agregados múltiples y la conservación de semanas de compra.

### 4. Cerrar el tratamiento de ausencias y revisar las candidatas

- [ ] Distinguir cero real, ausencia de eventos previos, dato desconocido y agregado que corresponde a varias partidas.
- [ ] Revisar el tratamiento del retraso simulado en las semanas anteriores al inicio de la actividad.
- [ ] Repetir la revisión de las 47 candidatas sobre la versión final de los datos: presencia, tipo, cobertura, variación, redundancias y disponibilidad temporal.
- [ ] Documentar cualquier exclusión por razones de calidad, construcción o temporalidad; no confundirla con el resultado de un método de selección.
- [ ] Conservar el contexto del proyecto al interpretar los códigos de partida.

### 5. Completar el diccionario que consulta el dashboard

- [ ] Incorporar las 32 candidatas que todavía no tienen ficha individual en `variables_dashboard.csv`.
- [ ] Alinear las fichas con las reglas finalmente aplicadas: origen, unidad, cálculo o distribución, parámetros, respaldo y momento de disponibilidad.
- [ ] Comprobar que las descripciones distinguen datos empresariales, simulados y derivados, y los casos con varias partidas.

### 6. Comparar los tres métodos de selección acordados

- [x] Trabajar con Forward, Backward y Stepwise usando el mismo universo elegible, respuesta, codificación, criterio de selección y separación temporal.
- [x] Comparar resultados, complejidad, desempeño temporal y diagnósticos del ajuste.
- [x] Registrar predictores retenidos, fórmula completa y coeficientes. Sustituir el uso visible de cinco predictores fijos por el procedimiento acordado.
- [x] Incorporar al dashboard la elección del método y sus resultados, conservando el formato aprobado.

### 7. Revisar el producto completo contra la pauta

- [ ] Comprobar funcionamiento de filtros, gráficos, subpestañas de casas y edificios, diccionarios y resultados con los datos finales.
- [ ] Revisar coherencia entre pregunta, EDA, metodología, resultados y alcance de la aplicación a la constructora.
- [ ] Actualizar las instrucciones de ejecución y comprobar la reproducción del entregable.
- [ ] Retomar la matriz de cumplimiento de la pauta con evidencia de cada requisito.

## Avance del paso 1 — revisión documental

Se completó la inspección de las reglas implementadas y se agregó una matriz detallada de evidencia y decisiones a `MATRIZ_RESPALDO_REGLAS_SIMULACION.md`. Se verificaron fuentes abiertas y resúmenes, distinguiendo su alcance. La calibración numérica y la extracción de evidencia chilena permanecen pendientes; no se regeneraron datos. Antes de selección, resolver la relación impuesta entre presupuesto y consumo y el cero usado para salidas sin vínculo.

## Próxima acción

Se documentó `PROPUESTA_REGLAS_CONSUMO.md`: evidencia sobre cantidades, definiciones, mecanismo propuesto y archivos afectados. El usuario está de acuerdo con separar presupuesto y consumo, distinguir ausencias de ceros y coordinar fechas. Falta cerrar parámetros y reglas específicas, no volver a solicitar aprobación de esos principios.

Se completó una correspondencia documental conservadora sobre las 14.622 filas del maestro (1.654 códigos), separada por proyectos de casas y edificios. Documento: `CORRESPONDENCIA_MATERIALES_LITERATURA.md`; anexo con las 5.452 combinaciones proyecto–código–unidad–descripción. Se identificaron familias candidatas, servicios/conjuntos y registros aún sin correspondencia. No se asignaron tasas y no se excluyeron materiales del EDA.

Se revisaron las nueve exportaciones locales de Presto: el margen implícito no es identificable con sus campos. Evidencia en la sección 7 de `PROPUESTA_REGLAS_CONSUMO.md` y `anexos/revision_margenes_presto.json`. Conservar el presupuesto como referencia; no asumir margen cero ni sumar directamente pérdidas sobre cantidad neta. Este control de disponibilidad está cerrado, sin solicitar información confidencial.

Se completó `PARAMETROS_CONSUMO_PROPUESTOS.md`: cuadro por familia, referencia externa de hormigón/acero, propuesta k=0,95/1,00/1,05 como sensibilidad explícita, perfil acumulado, cierre temporal, balance con pendientes y tratamiento de captura. Se comprobó algebraicamente la conservación del perfil y la conversión de porcentajes externos. No se aplicaron los nuevos factores ni se regeneró.

**Paso 1 completado:** el usuario aceptó los factores 0,95/1,00/1,05 como sensibilidad y la comprobación adicional ±10%. Se cerró `config/simulacion/escenarios.json` (versión 3, ejecución futura `SIM-20261201-v4`) y se preservó la configuración anterior en `config/simulacion/historico/escenarios_SIM-20261130-v3.json`. La comprobación adicional variará solo k sobre el escenario base, manteniendo eventos y demás parámetros constantes. No se generaron bases ni resultados nuevos.

**Paso 2 completado:** generador v4, rutas de prueba, perfiles con cierre, saldo/pending, captura incompleta, auditoría separada, semillas por evento y sensibilidad adicional implementados. Se adaptaron la lectura del dashboard aprobado, el diccionario y el script de resúmenes. Seis pruebas del mecanismo, conciliación completa de ocho casos y carga R de 350.914 filas satisfactorias. Evidencia en `VALIDACION_GENERADOR_V4.md`. Las bases vigentes y sus resúmenes conservan sus hashes.

**Paso 3 completado:** ejecución oficial `SIM-20261201-v4` publicada después de generación temporal validada; ocho casos de conciliación y 18 controles de resúmenes satisfactorios. Respaldo v3 completo en `data/archive/SIM-20261130-v3/`. Maestro y trazabilidad conservados. Lectura oficial R: 350.914 filas, 56.046 respuestas desconocidas preservadas, claves únicas. Evidencia en `REGISTRO_REGENERACION_SIMULACION.md` y `anexos/validacion_regeneracion_v4.json`.

**Paso 4 — auditoría computacional completada:** `AUDITORIA_EDA_V4.md` registra cobertura por escenario/casas/edificios/proyecto, comparabilidad, composición de curvas y 47 candidatas en nueve ámbitos. Hallazgos: agregación parcial en ranking, tabla de escenarios desactualizada, componente Casas/Edificios ausente en el script aprobado pero localizado en `dashboard_unico.R`, y asociación avance–consumo casi perfecta impuesta por el mecanismo. No se editaron dashboards ni bases durante esta revisión.

**Ajustes acordados del EDA aplicados:** tabla de escenarios actualizada, Casas/Edificios reincorporadas, cobertura agregada, cuatro gráficos anteriores conservados y ajustados, curva de población estable y rankings con alcance de proyectos completos. Tabla de candidatas responde al ámbito activo. Pruebas Shiny de filtros y renderizado satisfactorias; vistas PNG revisadas y corregidas. Evidencia en `AJUSTES_EDA_V4.md`. No se modificaron las bases ni se ajustaron modelos. La revisión interactiva del dashboard completo en todas las resoluciones no se da por realizada.

**Próxima acción:** revisar redundancia, disponibilidad temporal y alcance del mecanismo simulado antes de comparar Forward/Backward/Stepwise. Conservar la estructura aprobada; no retirar gráficos sin acuerdo del usuario. Ninguna variable quedó seleccionada en esta revisión.

**Incorporaciones posteriores acordadas:** detalle de proyectos por material, rótulo claro de ceros, redondeo de cantidades pequeñas, aviso de curva simulada y versión de datos, matrices separadas de Spearman y V de Cramér con filtros. Pruebas matemáticas y reactivas satisfactorias; gráficos previos conservados. Registro: `ASOCIACIONES_EDA_V4.md`. El usuario puede revisar la presentación antes de retomar selección de variables.

**Matrices completas acordadas:** dos subpestañas fijas (numéricas/Spearman y categóricas/V de Cramér), con todas las variables disponibles del catálogo, códigos y diccionario; se retiró el selector de seis. Conservan filtros generales y Casas/Edificios. No se ajustaron modelos ni bases.


**Revisión previa a selección completada (v4):** 47 fichas y 423 revisiones sobre tres escenarios y tres ámbitos. Se distinguieron disponibilidad al cierre y al inicio semanal, retraso latente del generador, redundancia de precios, categorías nuevas y cobertura por calendario. Las pruebas de frontera temporal y eventos futuros pasaron. Evidencia: `REVISION_PREDICTORAS_V4.md`, `MATRIZ_REVISION_PREDICTORAS_V4.md` y `anexos/revision_predictoras_v4.json`. No se editaron el dashboard, las bases ni el modelo fijo. Los puntos antiguos sobre curvas lineales en el inventario se actualizaron al perfil S de v4.

**Siguiente trabajo:** preparar una comparación reproducible de Forward/Backward/Stepwise. Antes del ajuste, resolver representación de dependencias exactas, codificación de categorías nuevas y alcance asociativo frente a anticipación; usar la misma muestra por método. El retraso completo simulado no es atraso semanal medido y el avance del domingo no está disponible al inicio del lunes. La evaluación global base termina solo con casas: no atribuir sus métricas a edificios. La auditoría no eligió un modelo ni retiró variables del EDA.


**Universo asociativo cerrado:** se fijaron 42 candidatas y cinco exclusiones de construcción en `config/modelado/elegibilidad_asociativa_v4.json`. Se excluyen retraso completo interno, dos precios de compra anclados a Presto, indicador duplicado de predecesora y código sintético de bodega. Se mantienen avance y compra contemporáneos porque el objetivo es asociación. Documento de referencia: `UNIVERSO_SELECCION_CERRADO_V4.md`. No se condiciona el trabajo a obtener consumo real. Las 47 variables siguen en el EDA; la configuración no se conectó aún al dashboard ni se ejecutaron modelos. Próximo paso: preparar la base conjunta estimable con tratamiento explícito de dependencias, y comparar los tres métodos sobre la misma muestra.


**Base común preparada y dependencias comprobadas:** copias analíticas separadas en `outputs/modelado_v4/base_comun/`, 350.914 filas conservadas y 56.046 respuestas desconocidas preservadas. Calendarios definidos antes del filtro, preparación aprendida solo en ajuste, partidas contextualizadas por proyecto y categorías nuevas trazadas. Se demostraron dependencias exactas entre factores y características; el diseño completo base tendría 4.199 columnas y no es estimable tal como está. No se ejecutaron modelos ni se cambiaron las 42 candidatas. Evidencia: `PREPARACION_BASE_COMUN_V4.md` y `anexos/preparacion_base_comun_v4.json`. **Siguiente asunto:** acordar representación de identificadores frente a características anidadas, comprobar rango resultante, ajustar un modelo provisional y revisar/tratar los diagnósticos antes de seleccionar variables.


**Propuesta de representación comprobada:** perfil provisional de 37 efectos, cuatro identificadores conservados para agrupación y proveedor como alternativa al conteo de órdenes. El registro de 42 no cambia. Los perfiles con conteo (187 columnas) y con proveedor (192) tienen rango completo en los tres escenarios con dos tolerancias. Se propone el conteo por interpretación, no por AIC ni por usar la respuesta. No se ajustaron regresiones ni se ejecutaron selectores. Evidencia: `REPRESENTACION_PROVISIONAL_V4.md` y `anexos/representacion_provisional_v4.json`. **Próximo paso:** ajustar el provisional con la representación explícita y revisar/tratar diagnósticos. Antes de los tres selectores, cerrar qué efectos compartirán, sin afirmar que los 37 términos ya fueron seleccionados. Mantener códigos en datos no equivale a controlar sus efectos estadísticamente.


**Diagnóstico provisional ejecutado:** tres escenarios, perfil de 37 términos/187 coeficientes, solo ajuste conocido; validación y prueba intactas. Se calcularon RESET, BP-Koenker, Shapiro en muestra reproducible de 5.000, GVIF con factores, correlaciones en semanas realmente consecutivas y Cook. Se generaron 12 figuras y resultados trazables. R² casi 1 se debe al mecanismo avance×factor; la referencia fija tiene prácticamente el mismo RMSE que OLS. Hay colinealidad aproximada, heterocedasticidad, colas y dependencia residual; no se aplicaron correcciones ni selectores. Evidencia: `DIAGNOSTICO_PROVISIONAL_V4.md` y sus anexos. **Próximo paso:** acordar tratamientos justificados, empezando por el alcance del ajuste mecánico y la representación de calendario/recepciones, antes de comparar selectores. El informe puede iniciar contexto, datos y metodología desde ahora; el dashboard sigue intacto.


## Estado vigente — 2 de diciembre de 2026

Alcance del chat: finalizar exclusivamente el dashboard. Punto 1 comprobado y documentado en `TRATAMIENTOS_MODELO_V4.md`. Se corrigió la codificación de unidades (234 filas del maestro, sin imputación), se recalcularon copias analíticas versión 2, se verificó perfil de 33 términos y sensibilidad de 32, y covarianzas robustas. VIF máximo base bajó de 1699,52 a 19,97; persisten estructuras residuales y la identidad avance–consumo. No se eliminaron influyentes ni se regeneraron simulaciones. Todos los resultados para continuar están en carpetas con sufijo `unidades_v2`; los anteriores son históricos. Solo cambió en el dashboard el cuerpo de la función de homologación; diseño y contenido preservados.

Siguiente punto: cerrar y ejecutar comparación común de Forward/Backward/Stepwise sobre el perfil tratado explícito, fuera del dashboard, con la misma muestra. Recalcular diagnósticos y covarianzas de los modelos que resulten; no declarar inferencia final a partir de covarianzas provisionales indefinidas o reparadas. Después: integrar resultados, revisar comparaciones, datos/diccionarios, filtros, presentación, ejecución reproducible y pauta final según el listado acordado.


**Punto 2 ejecutado — comparación de selección:** Forward, Backward y Stepwise sobre los mismos 33 términos, filas y codificación en los tres escenarios. QR comprimido validado contra stats::step y ajuste directo; sin muestrear. Nueve búsquedas en unos 61,88 s, cinco fórmulas distintas en total. Base: Forward/Stepwise un predictor y Backward cuatro. Favorable: tres métodos con tres términos. Adverso: Forward/Stepwise tres y Backward cinco. La referencia fue Forward por regla de validación y empate técnico/menor complejidad; prueba solo de esa referencia. Diagnósticos y covarianzas recalculados, supuestos no declarados universalmente cumplidos. Evidencia: `COMPARACION_SELECCION_AIC_V4.md`, `anexos/seleccion_aic_v4.json` y `outputs/modelado_v4/seleccion_aic_v4/`. **Siguiente: punto 3, integrar resultados y elección de método en el dashboard aprobado**, sin retirar gráficos/pestañas. El dashboard aún contiene su modelo antiguo y en esta comparación permaneció intacto.


**Revision de relacion y diagnosticos completada — estado vigente:** se verifico sin reajustar que las 294.868 respuestas conocidas difieren de avance incremental por factor solo dentro de la cota de redondeo. La auditoria fisica tiene cero pendientes y cero salidas distintas de la necesidad en los tres escenarios. Se revisaron las cinco formulas seleccionadas: cuatro no rechazan RESET y Backward base si; las cinco rechazan homocedasticidad y normalidad, persiste correlacion semanal descriptiva, y la colinealidad depende de la formula. Los patrones residuales deben leerse considerando que el error es principalmente numerico y generado. Evidencia detallada: `REVISION_RELACION_Y_DIAGNOSTICOS_V4.md` y `outputs/modelado_v4/revision_relacion_diagnosticos_v4/resumen.json`. **Antes de integrar (punto 3), acordar el alcance:** conservar recuperacion de mecanismo como demostracion metodologica o especificar otra construccion justificada si se requiere identificar aportes independientes. No regenerar, agregar ruido, sustituir respuesta ni retirar avance de forma automatica. La sensibilidad de 32 terminos no es un modelo final elegido ni una solucion demostrada. Datos y dashboard intactos.

**Sensibilidad sin incremento revisada por familias:** los 32 términos explican el incremento de avance con prácticamente el mismo R² con que explican consumo. En validación, el presupuesto semanal domina en base y favorable; el avance acumulado aporta más en adverso. Al retirar ambas representaciones de la curva, el R² baja a 0,263, 0,331 y 0,211. Retirar además consumo previo casi no cambia esos valores. Historial logístico aislado aporta R² entre 0,109 y 0,194; estructura estática y compra contemporánea no generalizan. Los diagnósticos del perfil completo rechazan RESET, homocedasticidad y normalidad en los tres escenarios, con dependencia y VIF máximos de 17,85 a 19,96. No ejecutar selectores sobre esta alternativa como modelo final sin cambiar y justificar antes el objetivo generador. Evidencia: `REVISION_SENSIBILIDAD_SIN_INCREMENTO_V4.md` y `outputs/modelado_v4/revision_sensibilidad_sin_incremento_v4_v2/resumen.json`. Prueba reservada, fuentes intactas y dashboard sin cambios.

**Punto 3 integrado en el dashboard:** `dashboard_u3Final.R` permite elegir Forward AIC, Backward AIC o Stepwise AIC y cambia los resultados precalculados según el escenario. Se incorporaron términos, comparación temporal, tipo de regresión, fórmula, coeficientes, errores estándar de sensibilidad, diagnósticos, prueba reservada del método de referencia y revisión sin avance incremental. Proyecto y clasificación conservan su efecto sobre EDA, comparaciones y MRP, pero no reajustan el modelo global. No se retiraron gráficos ni pestañas y no se modificaron bases. Prueba: `tests/verificar_integracion_modelos_dashboard_v4.R`. Documento: `INTEGRACION_MODELOS_DASHBOARD_V4.md`. **Siguiente punto:** revisar y cerrar la presentación de Friedman/Wilcoxon/Holm y luego ejecutar la auditoría funcional y visual completa contra la pauta.

**Replanteamiento anticipatorio — paso 1 completado:** después de comprobar que la regresión contemporánea recupera casi exactamente el mecanismo simulado, se cerró un universo anticipatorio con corte lunes 00:00 y la misma respuesta. Las 47 variables quedaron clasificadas en 22 candidatas existentes, una transformación, seis resúmenes de órdenes por reconstruir estrictamente antes del lunes, tres variables de planificación para sensibilidad, cuatro identificadores de agrupación y once exclusiones. Se verificaron cobertura y variación en los tres escenarios; además, 2.220, 1.791 y 2.150 órdenes base/favorable/adverso caen en un lunes de corte, por lo que los acumulados actuales no se usarán directamente. Evidencia: `UNIVERSO_ANTICIPATORIO_V4.md`, `config/modelado/elegibilidad_anticipatoria_v4.json` y `docs/anexos/universo_anticipatorio_v4.json`. No se ajustaron modelos ni se modificaron dashboard o bases. **Siguiente paso:** reconstruir los seis resúmenes de órdenes y preparar la matriz común anticipatoria antes de ejecutar Forward/Backward/Stepwise.

**Reconstrucción anticipatoria completada:** se generaron copias analíticas separadas en `outputs/modelado_v4/base_comun_anticipatorio_v4/` con `cantidad_ordenada_acumulada_previa`, `valor_orden_acumulado_previo`, `plazo_comprometido_promedio_previo`, `ordenes_previas_estrictas`, `dias_desde_ultima_orden_previa` y `proveedor_ultimo_previo`. La regla fue `fecha_orden < periodo`; no se modificaron las bases originales, el dashboard ni las respuestas. La prueba `tests/verificar_reconstruccion_ordenes_anticipatorias_v4.R` confirmó filas, respuestas y claves preservadas y ninguna orden contemporánea incluida. **Siguiente paso:** preparar y auditar la matriz común anticipatoria antes de ejecutar los tres selectores.

**Matriz común anticipatoria completada:** se preparó `outputs/modelado_v4/matriz_anticipatoria_v4/` con 28 términos y 177 columnas codificadas. El primer intento detectó una dependencia exacta: la categoría “Sin orden previa” de `proveedor_ultimo_previo` queda determinada por `ordenes_previas_estrictas`; por eso el proveedor se conserva para trazabilidad/sensibilidad, pero se excluye del universo principal. Tras esa decisión documentada, el rango fue 177/177 en base, favorable y adverso. Las categorías nuevas se registraron y se codifican con la referencia aprendida en ajuste para mantener las mismas columnas; la selección aún no se ejecutó. Evidencia: `src/eda/preparar_matriz_anticipatoria_v4.R` y `tests/verificar_matriz_anticipatoria_v4.R`. **Siguiente paso:** ejecutar la comparación común de Forward, Backward y Stepwise sobre esta matriz, manteniendo la prueba final reservada.
## Actualización 2026-12-02 — selección anticipatoria ejecutada

- Se ejecutaron Forward AIC, Backward AIC y Stepwise AIC sobre la matriz anticipatoria v4, sin consultar la prueba temporal ni modificar el dashboard.
- Los tres métodos coincidieron dentro de cada escenario: 22 términos en base, 23 en favorable y 22 en adverso.
- Las métricas de validación y la evidencia quedaron en `outputs/modelado_v4/seleccion_anticipatoria_v4/` y se verificaron con `tests/verificar_seleccion_anticipatoria_v4.R`.
- Falta revisar diagnósticos y estabilidad temporal antes de seleccionar una referencia para el dashboard.
