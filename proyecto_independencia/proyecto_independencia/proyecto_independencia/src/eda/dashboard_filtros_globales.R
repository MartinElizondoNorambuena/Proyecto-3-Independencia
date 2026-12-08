filtros_globales_ui <- function(id) {
  ns <- NS(id)
  tagList(
    h2("Filtros"),
    selectInput(ns("escenario_id"), "Escenario",
                choices = c("Favorable" = "favorable", "Base" = "base", "Adverso" = "adverso"),
                selected = "base"),
    uiOutput(ns("ayuda_escenario")),
    selectInput(ns("clasificacion_oficial"), "Tipo de proyecto",
                choices = c("Todas", "DS19", "DS49", "DS01", "Inmobiliaria"),
                selected = "Todas"),
    selectInput(ns("proyecto_id"), "Proyecto", choices = c("Todos los proyectos" = "__ALL__")),
    uiOutput(ns("estado_filtro")),
    hr(),
    p(class = "filter-help", "Los proyectos se actualizan según el tipo seleccionado."),
    p(class = "filter-help", "Los filtros se aplican a EDA, diagnóstico y resultados; contexto y diccionarios tienen selectores propios."),
    p(class = "filter-help", "La selección y regresión se calcula con el botón inferior y los filtros activos.")
  )
}

filtros_globales_server <- function(id, proyectos) {
  moduleServer(id, function(input, output, session) {
    catalogo <- unique(proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])

    observeEvent(input$clasificacion_oficial, {
      clase <- input$clasificacion_oficial
      disponibles <- if (identical(clase, "Todas")) catalogo else catalogo[catalogo$clasificacion_oficial == clase, ]
      sin_datos <- nrow(disponibles) == 0
      choices <- if (sin_datos) {
        c("Sin proyectos disponibles" = "__NONE__")
      } else {
        encabezado <- if (identical(clase, "Todas")) "Todos los proyectos" else "Todos los proyectos de esta clasificación"
        c(setNames("__ALL__", encabezado), setNames(disponibles$proyecto_id, disponibles$nombre))
      }
      updateSelectInput(session, "proyecto_id", choices = choices, selected = if (sin_datos) "__NONE__" else "__ALL__")
      session$sendCustomMessage("toggle-project", list(id = session$ns("proyecto_id"), disabled = sin_datos))
    }, ignoreInit = FALSE)

    output$estado_filtro <- renderUI({
      if (identical(input$clasificacion_oficial, "DS01"))
        div(class = "empty-filter", strong("Sin proyectos DS01"), p("La entrega actual no contiene proyectos de esta clasificación."))
    })

    output$ayuda_escenario <- renderUI({
      textos <- c(
        favorable = "Menores retrasos, plazos y variabilidad simulada.",
        base = "Condiciones intermedias para demostrar el flujo analítico.",
        adverso = "Mayores retrasos, plazos, parcialidad y variabilidad simulada."
      )
      div(class = paste("scenario-help", paste0("scenario-", input$escenario_id)), textos[[input$escenario_id]])
    })

    list(
      escenario = reactive(input$escenario_id),
      clasificacion = reactive(input$clasificacion_oficial),
      proyecto = reactive(input$proyecto_id),
      hay_datos = reactive(!identical(input$proyecto_id, "__NONE__"))
    )
  })
}
