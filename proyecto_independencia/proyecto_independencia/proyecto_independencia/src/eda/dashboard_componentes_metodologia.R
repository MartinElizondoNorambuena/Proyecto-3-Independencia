referencia_dashboard_ui <- function(texto, url = NULL) {
  if (is.null(url)) return(tags$span(class = "method-reference", texto))
  tags$a(class = "method-reference", href = url, target = "_blank", rel = "noopener noreferrer", texto)
}

ficha_base_ui <- function(titulo, origen, fila, logica, proposito, referencias, limitacion) {
  tags$details(
    class = "data-method-card",
    tags$summary(
      tags$span(class = "data-method-title", titulo),
      tags$span(class = paste("origin-chip", paste0("origin-", origen$clase)), origen$etiqueta)
    ),
    div(
      class = "data-method-body",
      div(class = "method-field", strong("Una fila representa"), p(fila)),
      div(class = "method-field", strong("Cómo se obtuvo"), p(logica)),
      div(class = "method-field", strong("Función en el análisis"), p(proposito)),
      div(
        class = "method-field",
        strong("Origen y respaldo"),
        tags$ul(lapply(referencias, function(ref) tags$li(referencia_dashboard_ui(ref$texto, ref$url))))
      ),
      div(class = "method-limit", strong("Límite de interpretación: "), limitacion)
    )
  )
}

bloque_bases_ui <- function(titulo, introduccion, ...) {
  div(
    class = "data-methodology",
    div(class = "data-methodology-heading", h3(titulo), p(introduccion)),
    div(class = "data-method-grid", ...)
  )
}

nota_bivariada_ui <- function(texto) {
  p(class = "chart-note", strong("Lectura bivariada: "), texto)
}

explicacion_grafico_ui <- function(ns, id, como_leer, avanzada = FALSE) {
  div(
    class = paste("chart-explanation", if (avanzada) "chart-explanation-advanced" else ""),
    p(class = "chart-how-to", strong("Qué muestra: "), como_leer),
    uiOutput(ns(id))
  )
}

interpretacion_grafico_ui <- function(texto, cautela = NULL, detalle_tecnico = NULL) {
  tagList(
    p(class = "chart-interpretation", strong("Qué se observa con los filtros actuales: "), texto),
    if (!is.null(cautela)) p(class = "chart-caution", strong("Qué significa para este EDA: "), cautela),
    if (!is.null(detalle_tecnico)) tags$details(
      class = "technical-detail",
      tags$summary("Ver detalle técnico"),
      p(detalle_tecnico)
    )
  )
}

texto_correlacion_descriptiva <- function(rho) {
  if (!is.finite(rho)) return("La relación no puede resumirse con una correlación porque una de las variables casi no cambia en la selección.")
  magnitud <- if (abs(rho) < 0.2) "muy débil" else if (abs(rho) < 0.4) "débil" else if (abs(rho) < 0.6) "moderada" else if (abs(rho) < 0.8) "marcada" else "muy marcada"
  direccion <- if (rho > 0) "positiva" else if (rho < 0) "negativa" else "sin dirección"
  paste0("La asociación monotónica descriptiva es ", magnitud, " y ", direccion, " (rho de Spearman = ", format(round(rho, 2), decimal.mark = ","), ").")
}
