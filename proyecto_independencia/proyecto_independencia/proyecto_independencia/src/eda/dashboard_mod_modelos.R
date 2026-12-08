referencia_modelo_ui <- function(texto, url = NULL) {
  if (is.null(url)) return(tags$li(texto))
  tags$li(tags$a(href = url, target = "_blank", rel = "noopener noreferrer", texto))
}

campo_modelo_ui <- function(titulo, texto) {
  div(class = "model-field", strong(titulo), p(texto))
}

ficha_modelo_ui <- function(etapa, titulo, estado, estado_clase, pregunta, metodo,
                            variables, supuestos, interpretacion, entrega,
                            limite, referencias) {
  tags$details(
    class = "model-detail-card",
    tags$summary(
      tags$span(class = "model-stage", etapa),
      tags$span(class = "model-title", titulo),
      tags$span(class = paste("model-status", estado_clase), estado)
    ),
    div(
      class = "model-detail-body",
      campo_modelo_ui("Pregunta que responde", pregunta),
      campo_modelo_ui("Método propuesto", metodo),
      campo_modelo_ui("Variables necesarias", variables),
      campo_modelo_ui("Supuestos que deben comprobarse", supuestos),
      campo_modelo_ui("Cómo se interpreta", interpretacion),
      campo_modelo_ui("Qué entregará", entrega),
      div(class = "method-limit", strong("Límite actual: "), limite),
      div(
        class = "model-references",
        strong("Respaldo"),
        tags$ul(lapply(referencias, function(ref) referencia_modelo_ui(ref$texto, ref$url)))
      )
    )
  )
}

estado_variable_ui <- function(texto, clase) {
  span(class = paste("variable-status", clase), texto)
}

tabla_variables_etapas_ui <- function() {
  filas <- list(
    list("02", "proyecto_id", "Proyecto al que pertenece el registro", "Agrupar y filtrar comparaciones", "Identificador", "Proyecto", "Disponible", "Catálogo integrado desde fuentes empresariales", "Catálogo empresarial", "Validar continuidad del identificador", "status-available"),
    list("02", "material_id", "Código del material o recurso", "Parear presupuesto, compra y consumo", "Identificador", "Material", "Disponible", "Sábana de materiales y Presto", "Sábana de materiales y Presto", "Homologar códigos entre nuevas bases", "status-available"),
    list("02", "unidad_material", "Unidad en que se mide el material", "Evitar comparaciones incompatibles", "m², m³, kg, un, etc.", "Material", "Disponible · validar", "Sábana de materiales y Presto", "Todas las bases empresariales", "Confirmar equivalencias y conversiones", "status-partial"),
    list("02", "cantidad_presupuestada_periodo", "Necesidad presupuestada asignada a un período", "Primera medida de la comparación relacionada", "Unidad del material", "Material–actividad–período", "Parcial", "Cantidad Presto real; distribución temporal simulada", "Presto y Carta Gantt real", "Reemplazar la distribución temporal", "status-partial"),
    list("02", "cantidad_comprada_periodo", "Cantidad ordenada durante el período", "Segunda medida de la comparación relacionada", "Unidad del material", "Material–proyecto–período", "Simulada", "Órdenes de compra simuladas", "Órdenes de compra reales", "Reemplazar cantidades y fechas", "status-simulated"),
    list("02", "cantidad_consumida_periodo", "Cantidad asociada con uso de obra durante el período", "Tercera medida de la comparación relacionada", "Unidad del material", "Material–actividad–período", "Estimada", "Salidas de bodega simuladas y trazables", "Movimientos de bodega reales", "Definir y validar el criterio de consumo", "status-simulated"),
    list("02", "periodo", "Ventana temporal común de comparación", "Alinear presupuesto, compra y consumo", "Fecha o semana", "Período", "Simulado", "Calendario de simulación", "Fechas reales de órdenes, bodega y avance", "Definir frecuencia común", "status-simulated"),
    list("02", "partida_id", "Partida de obra asociada con el material", "Comparar dentro de actividades equivalentes", "Identificador", "Partida", "Pendiente", "No está poblada adecuadamente", "Presto, Gantt y registros de consumo", "Construir vínculo real material–partida", "status-missing"),
    list("02", "tipologia_id", "Tipología constructiva asociada", "Estratificar los resultados", "Identificador", "Tipología", "Parcial", "Cruce disponible para parte del alcance", "Catálogo empresarial validado", "Completar y validar cobertura", "status-partial"),
    list("03", "avance_observado_pct", "Avance físico registrado a la fecha", "Variable explicativa de la relación avance–consumo", "Porcentaje", "Actividad–período", "Simulada", "Carta Gantt y retrasos simulados", "Avance físico o Carta Gantt real", "Reemplazar por mediciones reales", "status-simulated"),
    list("03", "actividad_id", "Actividad con la que se vinculan avance y materiales", "Unir programación, consumo y presupuesto", "Identificador", "Actividad", "Provisional", "Actividad generada desde la estructura Presto", "Carta Gantt y codificación empresarial", "Homologar con actividades reales", "status-partial"),
    list("03", "cobertura_consumo_pct", "Proporción de salidas que puede vincularse con una actividad", "Medir la confiabilidad del consumo estimado", "Porcentaje", "Proyecto–período", "Derivada de simulación", "Movimientos simulados", "Movimientos de bodega reales", "Recalcular y fijar umbral de calidad", "status-simulated")
  )
  encabezados <- c("Etapa", "Variable requerida", "Qué representa", "Función en el análisis", "Unidad o formato", "Nivel de observación", "Disponibilidad actual", "Fuente actual", "Fuente real esperada", "Acción pendiente")
  tags$div(
    class = "requirements-table-wrap",
    tags$table(
      class = "requirements-table",
      tags$thead(tags$tr(lapply(encabezados, tags$th))),
      tags$tbody(lapply(filas, function(fila) {
        tags$tr(
          tags$td(fila[[1]]), tags$td(code(fila[[2]])), tags$td(fila[[3]]), tags$td(fila[[4]]),
          tags$td(fila[[5]]), tags$td(fila[[6]]), tags$td(estado_variable_ui(fila[[7]], fila[[11]])),
          tags$td(fila[[8]]), tags$td(fila[[9]]), tags$td(fila[[10]])
        )
      }))
    )
  )
}
modelos_ui <- function(id) {
  tagList(
    div(
      class = "section-intro",
      h2("Modelos y etapas siguientes"),
      p("Métodos vinculados directamente con las preguntas y etapas comprometidas en el Data Brief.")
    ),
    div(
      class = "method-alert",
      strong("No se han ajustado modelos con los datos simulados"),
      p("El EDA permitió revisar estructura y factibilidad, pero no produjo evidencia empresarial. Las decisiones definitivas requieren las bases reales de compras, avance y bodega prometidas por la empresa.")
    ),
    div(
      class = "eda-decision-box",
      h3("Lo que el EDA permite concluir antes de modelar"),
      tags$ul(
        tags$li("La compra respecto del presupuesto casi no cambia dentro de cada escenario porque fue fijada por la simulación."),
        tags$li("No se observa una relación clara entre avance y consumo estimado en los datos simulados."),
        tags$li("Faltan etapas tempranas de obra y el consumo estimado no equivale todavía a uso físico confirmado."),
        tags$li("Por estas razones, hoy se puede especificar el análisis, pero no estimar ni validar sus resultados para la empresa.")
      )
    ),
    div(
      class = "commitment-strip",
      div(class = "commitment-item committed", strong("01"), span("Integrar datos"), tags$small("Comprometida")),
      div(class = "commitment-item committed", strong("02"), span("Stock y consumo"), tags$small("Comprometida")),
      div(class = "commitment-item committed", strong("03"), span("Material y avance"), tags$small("Comprometida")),
      div(class = "commitment-item conditioned", strong("04"), span("Priorizar materiales"), tags$small("Fuera de esta entrega")),
      div(class = "commitment-item conditioned", strong("05"), span("Cuándo comprar"), tags$small("Fuera de esta entrega")),
      div(class = "commitment-item conditioned", strong("06"), span("Cuánto comprar"), tags$small("Fuera de esta entrega"))
    ),
    div(
      class = "data-readiness-grid",
      div(
        class = "readiness-card readiness-available",
        h3("Información disponible actualmente"),
        p("La sábana de materiales y Presto aportan proyectos, materiales, unidades, cantidades, precios e importes presupuestarios. También están disponibles las clasificaciones confirmadas de los proyectos. Algunos vínculos con partidas y tipologías requieren validación adicional.")
      ),
      div(
        class = "readiness-card readiness-missing",
        h3("Información real todavía necesaria"),
        p("Faltan las órdenes de compra, recepciones, movimientos de bodega, fechas y períodos operacionales, Carta Gantt o avance físico, y los vínculos reales entre materiales, partidas y actividades. Hasta recibirlos, esas dimensiones se representan provisionalmente mediante simulación.")
      )
    ),
    div(
      class = "requirements-card",
      h3("Variables necesarias y estado actual"),
      p("La tabla identifica por nombre las variables centrales de las etapas 02 y 03, su nivel de observación, la fuente utilizada actualmente y lo que deberá reemplazarse o validarse cuando lleguen los datos empresariales."),
      tabla_variables_etapas_ui()
    ),    h3(class = "model-section-title", "Métodos del alcance comprometido"),
    p(class = "model-section-help", "Las etapas 01–03 forman parte del alcance acordado. Su aplicación inferencial queda pendiente hasta contar con datos reales suficientes."),
    div(
      class = "model-detail-grid",
      ficha_modelo_ui(
        "Etapa 02", "Comparación de cantidades relacionadas", "Comprometida · pendiente de datos reales", "status-pending",
        "¿Existen diferencias entre las cantidades presupuestadas, compradas y observadas para un mismo material?",
        "Comparación pareada por material. Si las diferencias cumplen razonablemente normalidad se utilizará un enfoque paramétrico para medidas repetidas; si no, una alternativa no paramétrica como Friedman, seguida de comparaciones pareadas justificadas.",
        "Cantidad presupuestada, comprada y observada; mismo material, unidad, proyecto, alcance y período.",
        "Pareamiento válido, unidades homologadas, independencia entre unidades de análisis y revisión de distribución, valores atípicos y datos faltantes.",
        "Indicará si las tres mediciones presentan diferencias sistemáticas y entre qué pares aparecen. No identificará por sí sola la causa de la diferencia.",
        "Diferencias absolutas y porcentuales, intervalos de incertidumbre, contraste global y comparaciones por material, partida y tipología cuando la cobertura lo permita.",
        "La compra fue fijada por escenario y el consumo actual es estimado. Aplicar pruebas a esta simulación produciría significancia artificial, no evidencia de la empresa.",
        list(list(texto = "Data Brief, etapa 02: comparación de medidas relacionadas.", url = NULL))
      ),
      ficha_modelo_ui(
        "Etapa 03", "Regresión lineal y vinculación inicial MRP", "Comprometida · pendiente de datos reales", "status-pending",
        "¿Cómo se relaciona el avance físico con el consumo observado y cómo pueden ordenarse las necesidades de materiales según la programación de obra?",
        "Se comenzará con una regresión lineal simple para estudiar la relación entre avance y consumo. Luego se evaluará una regresión lineal múltiple (multivariable) que incorpore material, partida, tipología o proyecto cuando los datos reales y el tamaño muestral lo permitan. Como parte inicial del MRP, las necesidades presupuestadas se vincularán con las actividades y sus períodos para construir un calendario de requerimientos brutos. Esta etapa no calculará requerimientos netos ni reglas de pedido.",
        "Respuesta del modelo: consumo observado por actividad y período, expresado en una unidad comparable. Predictores: avance físico y, en el modelo múltiple, material, partida, tipología y proyecto. Para el MRP inicial: material homologado, cantidad presupuestada por actividad y fechas o períodos de la Carta Gantt.",
        "Para la regresión se revisarán linealidad, independencia y dependencia temporal, varianza aproximadamente constante, distribución de los residuos para la inferencia, baja multicolinealidad y observaciones influyentes. Para el MRP inicial se requieren códigos y unidades homologados, actividades vinculables y una programación con fechas confiables.",
        "En la regresión simple, el coeficiente de avance indicará el cambio promedio del consumo asociado con un aumento del avance. En la regresión múltiple, cada coeficiente se interpretará manteniendo constantes las demás variables incluidas. El calendario MRP indicará necesidades brutas por período, no una orden de compra recomendada.",
        "Coeficientes, intervalos de incertidumbre, R² y R² ajustado, diagnósticos de residuos y consumo esperado para perfiles comparables. Además, una tabla inicial de materiales, actividades, fechas y requerimientos brutos por período. No entregará fechas ni cantidades óptimas de compra.",
        "El EDA simulado no muestra una asociación clara y contiene patrones impuestos por las reglas de generación. Por eso no corresponde ajustar ni seleccionar el modelo final con estos datos. El MRP se limita a su parte inicial; el cálculo completo de inventario, requerimientos netos, cuándo comprar y cuánto comprar queda fuera del alcance de esta entrega.",
        list(
          list(texto = "Data Brief, etapa 03: modelos de regresión y vinculación inicial de necesidades con la programación de obra.", url = NULL),
          list(texto = "Kar y Jha (2021): uso de regresión simple y múltiple para estudiar factores de abastecimiento en construcción.", url = "https://doi.org/10.1061/(ASCE)CO.1943-7862.0001998"),
          list(texto = "Limbong et al. (2013) y Widhiawati et al. (2022): vinculación de necesidades de materiales con la programación de obra mediante MRP.", url = NULL)
        )
      )
    ),
    h3(class = "model-section-title", "Etapas posteriores fuera del alcance de esta entrega"),
    div(
      class = "conditional-note",
      strong("El alcance comprometido termina en la etapa 03."),
      p("La etapa 03 incluirá solamente la vinculación inicial entre materiales, actividades y programación. El MRP completo y las decisiones de cuándo y cuánto comprar corresponden a las etapas 05 y 06; no se desarrollarán en esta entrega por el tiempo disponible y porque requieren datos reales de demanda, inventario, costos y tiempos de reposición.")
    ),
    div(
      class = "future-stage-grid",
      div(class = "future-stage-card", h3("04 · Priorizar materiales"), p(strong("Método previsto: "), "clasificación ABC–XYZ complementada con lead time."), p(strong("Entregará: "), "grupos de materiales según importancia económica, variabilidad y riesgo de abastecimiento."), p(strong("Falta: "), "historia real de consumo y plazos."), tags$small("Respaldo: Stević y Merima (2021); Kar y Jha (2021).")),
      div(class = "future-stage-card", h3("05 · Cuándo comprar"), p(strong("Estado: "), "no se desarrollará en esta entrega."), p(strong("Desarrollo futuro: "), "punto de reposición (ROP) y stock de seguridad, integrados con un MRP completo."), p(strong("Requiere: "), "demanda, lead time, nivel de servicio e inventario reales."), tags$small("Respaldo: Kurniawan y Triana (2025); Limbong et al. (2013).")),
      div(class = "future-stage-card", h3("06 · Cuánto comprar"), p(strong("Estado: "), "no se desarrollará en esta entrega."), p(strong("Desarrollo futuro: "), "comparar L4L, EOQ, POQ y PPB dentro de un esquema MRP completo."), p(strong("Requiere: "), "costos de ordenar y almacenar, demanda y restricciones operacionales reales."), tags$small("Respaldo: Widhiawati et al. (2022); Kurniawan y Triana (2025)."))
    )
  )
}

modelos_server <- function(id) {
  moduleServer(id, function(input, output, session) {})
}
