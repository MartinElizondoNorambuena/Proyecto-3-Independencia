etiqueta_origen_catalogo <- function(codigo) {
  etiquetas <- c(
    real_maestro = "Dato empresarial integrado",
    derivada_real = "Dato derivado desde información empresarial",
    simulada = "Dato simulado provisional",
    simulada_con_ancla_real = "Simulado con referencia empresarial",
    derivada = "Dato derivado",
    derivada_simulada = "Derivado desde simulación",
    derivada_real_simulada = "Referencia empresarial distribuida mediante simulación",
    metadato_trazabilidad = "Metadato de trazabilidad",
    metadato_reproducibilidad = "Metadato de reproducibilidad",
    parametro_simulacion = "Parámetro de simulación",
    parametro_escenario = "Parámetro del escenario"
  )
  salida <- unname(etiquetas[as.character(codigo)])
  ifelse(is.na(salida), as.character(codigo), salida)
}
calidad_ui <- function(id) {
  ns <- NS(id)
  opciones_bases <- c(
    "Referencia presupuestaria Presto" = "maestro_presupuesto",
    "Programación de obra" = "programacion_obra",
    "Avance de obra" = "avance_obra",
    "Órdenes de compra" = "ordenes_compra",
    "Recepciones" = "recepciones",
    "Movimientos de bodega" = "movimientos_bodega",
    "Consumo analítico" = "consumo_analitico"
  )
  tagList(
    div(
      class = "section-intro",
      h2("Calidad, bases y variables"),
      p("Consulta la función, el origen y la forma de obtención de cada base y variable utilizada en el EDA.")
    ),
    div(
      class = "catalog-panel",
      h3("Diccionario interactivo de la simulación"),
      p(class = "catalog-help", "Selecciona una base de datos. Si requieres información específica sobre una variable, también puedes seleccionarla. El contenido distingue información empresarial, datos simulados provisionalmente y resultados derivados."),
      fluidRow(
        column(5, selectInput(ns("base_id"), "Base de datos", choices = opciones_bases, selected = "programacion_obra")),
        column(7, selectInput(ns("variable_id"), "Variable", choices = c("Todas las variables" = "__ALL__"), selected = "__ALL__"))
      )
    ),
    uiOutput(ns("ficha_base")),
    uiOutput(ns("ficha_variable")),
    div(
      class = "table-card variable-catalog-table",
      h3("Variables incluidas en la base seleccionada"),
      downloadButton(ns("descargar_catalogo"), "Descargar catálogo filtrado"),
      tableOutput(ns("tabla_variables"))
    ),
    tags$details(
      class = "quality-details",
      tags$summary("Cobertura y controles de consistencia"),
      fluidRow(
        column(6, div(class = "table-card", h3("Cobertura de dimensiones"), tableOutput(ns("cobertura")))),
        column(6, div(class = "table-card", h3("Controles de consistencia"), tableOutput(ns("controles"))))
      )
    ),
    tags$details(
      class = "quality-details",
      tags$summary("Parámetros de los escenarios"),
      div(class = "table-card", h3("¿Qué significa cada escenario?"), tableOutput(ns("escenarios")))
    ),
    div(
      class = "method-card",
      h3("Definición de N Viv."),
      p("Número de viviendas según criterio interno de Constructora Independencia: un pareo completo cuenta como una unidad y cada departamento como una vivienda."),
      h3("Alcance del análisis"),
      p("Las relaciones bivariadas del dashboard describen los patrones presentes en la selección. El análisis multivariado se reserva para datos reales con variación, tamaño muestral y estructura de dependencia verificables.")
    )
  )
}

calidad_server <- function(id, datos, filtros) {
  moduleServer(id, function(input, output, session) {
    variables_base <- reactive({
      req(input$base_id)
      datos$catalogo_variables[datos$catalogo_variables$base_id == input$base_id, ]
    })

    observeEvent(input$base_id, {
      d <- datos$catalogo_variables[datos$catalogo_variables$base_id == input$base_id, ]
      opciones <- c("Todas las variables" = "__ALL__", setNames(d$variable_id, d$variable_id))
      updateSelectInput(session, "variable_id", choices = opciones, selected = "__ALL__")
    }, ignoreInit = FALSE)

    output$ficha_base <- renderUI({
      req(input$base_id)
      b <- datos$catalogo_bases[datos$catalogo_bases$base_id == input$base_id, ]
      req(nrow(b) == 1)
      clase <- if (grepl("empresarial", tolower(b$origen_general))) "real" else if (grepl("derivada", tolower(b$origen_general))) "derivado" else "simulado"
      div(
        class = "catalog-base-card",
        div(
          class = "catalog-title-row",
          h3(b$etiqueta),
          span(class = paste("origin-chip", paste0("origin-", clase)), b$origen_general)
        ),
        div(
          class = "catalog-facts",
          div(strong("Una fila representa"), p(b$granularidad)),
          div(strong("Función en el análisis"), p(b$proposito)),
          div(strong("Cómo se obtuvo"), p(b$logica_resumen)),
          div(strong("Origen de la información y respaldo"), p(b$fuente_idea)),
          div(strong("Archivo"), p(code(b$archivo_patron))),
          div(class = "method-limit", strong("Límite de interpretación: "), b$limitacion)
        ),
        p(class = "catalog-count", paste(nrow(variables_base()), "variables documentadas en esta base."))
      )
    })

    output$ficha_variable <- renderUI({
      req(input$variable_id)
      if (identical(input$variable_id, "__ALL__")) {
        return(div(class = "catalog-placeholder", strong("Selecciona una variable"), p("El detalle mostrará qué significa, cómo se obtuvo, para qué se usa y qué fuente respalda su inclusión.")))
      }
      d <- variables_base()[variables_base()$variable_id == input$variable_id, ]
      req(nrow(d) == 1)
      div(
        class = "catalog-variable-card",
        div(class = "catalog-title-row", h3(code(d$variable_id)), span(class = "variable-type-chip", paste(d$tipo, "·", d$unidad))),
        div(
          class = "variable-detail-grid",
          div(strong("Qué representa"), p(d$definicion)),
          div(strong("Origen"), p(etiqueta_origen_catalogo(d$categoria_origen))),
          div(strong("Cómo se simuló, derivó o conservó"), p(d$regla_generacion)),
          div(strong("Uso en el EDA"), p(d$uso_eda)),
          div(strong("Origen o respaldo"), p(d$respaldo)),
          div(strong("Estado del parámetro"), p(d$estado_parametro))
        )
      )
    })

    output$tabla_variables <- renderTable({
      d <- variables_base()
      salida <- d[c("variable_id", "tipo", "unidad", "categoria_origen", "estado_parametro")]
      salida$categoria_origen <- etiqueta_origen_catalogo(salida$categoria_origen)
      names(salida) <- c("Variable", "Tipo", "Unidad", "Origen", "Estado")
      salida
    }, striped = TRUE, hover = TRUE, bordered = FALSE)

    output$descargar_catalogo <- downloadHandler(
      filename = function() paste0("catalogo_variables_", input$base_id, ".csv"),
      content = function(file) write.csv(variables_base(), file, row.names = FALSE, fileEncoding = "UTF-8")
    )

    output$cobertura <- renderTable(datos$cobertura, striped = TRUE, hover = TRUE, digits = 1)
    output$controles <- renderTable(datos$controles[c("control", "resultado", "estado", "detalle")], striped = TRUE, hover = TRUE)
    output$escenarios <- renderTable({
      data.frame(
        Escenario = c("Favorable", "Base", "Adverso"),
        `Retraso avance` = c("0 semanas", "1 semana", "3 semanas"),
        `Lead time inicial` = c("3–7 días", "5–14 días", "10–28 días"),
        `Entrega parcial` = c("10%", "25%", "45%"),
        `Compra/presupuesto` = c("100%", "105%", "110%"),
        `Cobertura del consumo estimado` = c("95%", "85%", "70%"), check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE)
  })
}
