library(shiny)

ruta_recursos_dashboard <- normalizePath("www", winslash = "/", mustWork = TRUE)
if ("dashboard-assets" %in% names(resourcePaths())) removeResourcePath("dashboard-assets")
addResourcePath("dashboard-assets", ruta_recursos_dashboard)

source("src/eda/dashboard_cargar_datos.R", local = TRUE, encoding = "UTF-8")
source("src/eda/dashboard_filtros_globales.R", local = TRUE, encoding = "UTF-8")
source("src/eda/dashboard_mod_proyecto_final.R", local = TRUE, encoding = "UTF-8")

datos <- cargar_datos_dashboard(".")
comparacion_dashboard <- construir_comparacion(datos)
modelado_dashboard <- construir_modelado(datos)

ui <- fluidPage(
  includeCSS("docs/dashboard_styles.css"),
  tags$head(tags$script(HTML(
    "Shiny.addCustomMessageHandler('toggle-project', function(x) {
       var node = document.getElementById(x.id);
       if (node) node.disabled = x.disabled;
     });"
  ))),
  div(
    class = "topbar",
    div(
      class = "brand-block",
      span(class = "project-label", "Proyecto 03 · Consultoría Estadística II"),
      h1("De la orden de compra macro a la compra por avance de obra"),
      p("Antecedentes metodológicos y preguntas estadísticas para estudiar el abastecimiento según el avance físico de la obra")
    ),
    div(
      class = "topbar-actions",
      tags$img(class = "company-logo", src = "dashboard-assets/logo_independencia.png", alt = "Constructora e Inmobiliaria Independencia"),
      tags$details(
        class = "authors-menu",
        tags$summary(title = "Ver autores y antecedentes del trabajo", "⋮"),
        div(
          class = "authors-card",
          strong("Autores"),
          p("Martín Elizondo Norambuena"),
          p("Francisca Aravena Garrido"),
          hr(),
          p(strong("Ramo: "), "Consultoría Estadística II"),
          p(strong("Profesor guía: "), "José Zúñiga Núñez"),
          p("Universidad Católica del Maule"),
          p("2026")
        )
      )
    )
  ),
  div(
    class = "app-shell",
    tags$aside(class = "filter-panel",
      filtros_globales_ui("filtros"),
      hr(),
      div(class="model-run-control",
        h3("Modelo estadístico"),
        p(class="filter-help","La regresión usa cinco predictores definidos previamente y se calcula con los filtros activos."),
        actionButton("ejecutar_modelo", "Calcular regresión", class="btn-primary"),
        uiOutput("estado_calculo_modelo"))),
    tags$main(
      class = "content-panel",
      tabsetPanel(
        id = "seccion",
        tabPanel("1 · Contexto y datos", contexto_ui("contexto")),
        tabPanel("2 · EDA e indicadores", eda_ui("eda")),
        tabPanel("3 · Etapas y métodos", metodologia_final_ui("metodologia")),
        tabPanel("4 · Diagnóstico", diagnostico_ui("diagnostico")),
        tabPanel("5 · Resultados", resultados_ui("resultados"))
      )
    )
  )
)

server <- function(input, output, session) {
  filtros <- filtros_globales_server("filtros", datos$proyectos)
  clave_filtros <- reactive(list(
    escenario=filtros$escenario(),
    clasificacion=filtros$clasificacion(),
    proyecto=filtros$proyecto()
  ))
  evaluacion_eda_reactiva <- reactive({
    evaluar_eda_temporal(filtrar_por_panel(modelado_dashboard, filtros, datos))
  })
  modelo_cache <- reactiveVal(NULL)
  modelo_reactivo <- reactive({
    estado <- modelo_cache()
    if (is.null(estado)) return(list(ok=FALSE,mensaje="Pulse «Calcular regresión» para obtener los resultados del modelo."))
    if (!identical(estado$clave, clave_filtros())) return(list(ok=FALSE,mensaje="Los filtros cambiaron. Vuelva a calcular el modelo para esta selección."))
    estado$resultado
  })
  observeEvent(input$ejecutar_modelo, {
    clave <- isolate(clave_filtros())
    base_modelo <- filtrar_por_panel(modelado_dashboard, filtros, datos)
    message("Calculando la regresión lineal con los filtros activos…")
    resultado <- tryCatch(
      ajustar_regresion(base_modelo),
      error=function(e) list(ok=FALSE,mensaje=paste("El cálculo se detuvo:",conditionMessage(e)))
    )
    modelo_cache(list(clave=clave,resultado=resultado))
  }, ignoreInit=TRUE)
  output$estado_calculo_modelo <- renderUI({
    estado <- modelo_cache()
    if (is.null(estado)) return(div(class="model-run-status","Modelo pendiente de cálculo."))
    if (!identical(estado$clave, clave_filtros())) return(div(class="model-run-status","Cambió un filtro. Actualice el cálculo para ver resultados coherentes."))
    if (isTRUE(estado$resultado$ok)) return(div(class="model-run-status model-run-success","Cálculo listo para los filtros actuales."))
    div(class="model-run-status",estado$resultado$mensaje)
  })
  contexto_server("contexto", datos)
  eda_server("eda", datos, filtros, comparacion_dashboard, modelado_dashboard, evaluacion_eda_reactiva)
  metodologia_final_server("metodologia")
  diagnostico_server("diagnostico", datos, filtros, comparacion_dashboard, modelado_dashboard, modelo_reactivo, evaluacion_eda_reactiva)
  resultados_server("resultados", datos, filtros, comparacion_dashboard, modelado_dashboard, modelo_reactivo)
}

app <- shinyApp(ui, server)
if (interactive() || sys.nframe() == 0) runApp(app, launch.browser = interactive())

