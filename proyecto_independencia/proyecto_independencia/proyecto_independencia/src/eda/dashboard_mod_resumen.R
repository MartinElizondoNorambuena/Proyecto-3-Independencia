panel_pendiente <- function(texto) {
  div(class = "pending-panel", h2(texto), p("Esta pestaña se conectará en la siguiente etapa del dashboard."))
}

resumen_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(
      class = "provenance-guide",
      strong("Cómo leer los resultados"),
      p("Los materiales, sus cantidades, precios e importes de referencia provienen de la sábana de materiales y de los archivos Presto entregados por la empresa. Las clasificaciones de los proyectos corresponden a información confirmada por la empresa. La programación, el avance, las órdenes, las recepciones y la bodega son bases simuladas; los indicadores de consumo se calculan a partir de ellas."),
      p(strong("Consumo estimado: "), "aproximación construida con salidas de bodega vinculadas a una actividad. No confirma que el material haya sido instalado o consumido físicamente en ese momento."),
      div(
        class = "origin-legend",
        span(class = "origin-chip origin-real", title = "Información recibida o confirmada por la empresa; puede estar ordenada o integrada, pero no fue inventada.", "Dato empresarial"),
        span(class = "origin-chip origin-simulado", title = "Información generada con reglas declaradas porque la base empresarial correspondiente aún no fue entregada.", "Dato simulado"),
        span(class = "origin-chip origin-derivado", title = "Resultado calculado desde otras variables, como una razón, suma, promedio o indicador de cobertura.", "Dato derivado")
      ),
      div(
        class = "origin-definitions",
        div(class = "origin-definition", strong("Dato empresarial: "), "información recibida o confirmada por la empresa; puede estar ordenada o integrada, pero no fue inventada."),
        div(class = "origin-definition", strong("Dato simulado: "), "información generada con reglas declaradas porque la base empresarial correspondiente aún no fue entregada."),
        div(class = "origin-definition", strong("Dato derivado: "), "resultado calculado desde otras variables, como una razón, suma, promedio o indicador de cobertura.")
      )
    ),
    uiOutput(ns("estado_vacio")),
    uiOutput(ns("kpis")),
    fluidRow(
      column(7, div(
        class = "chart-card",
        h3("¿Cómo se distribuye el valor presupuestario de los materiales analizados?"),
        plotOutput(ns("presupuesto_proyecto"), height = 390),
        explicacion_grafico_ui(ns, "presupuesto_interpretacion", "Las barras comparan el valor presupuestario de referencia. Una barra más larga representa mayor participación monetaria dentro de la selección.")
      )),
      column(5, div(
        class = "chart-card",
        h3("¿Cómo se comparan presupuesto, compra y consumo estimado?"),
        plotOutput(ns("comparacion_valores"), height = 390),
        explicacion_grafico_ui(ns, "comparacion_interpretacion", "Las tres barras usan una valorización común para comparar el total presupuestado, las compras simuladas y el consumo estimado desde salidas de bodega vinculadas con actividades.")
      ))
    ),
    div(class = "table-card", h3("Detalle del alcance seleccionado"), tableOutput(ns("tabla_proyectos")))
  )
}

tarjeta_kpi <- function(etiqueta, valor, ayuda) {
  div(class = "kpi-card", span(class = "kpi-label", etiqueta), strong(class = "kpi-value", valor), span(class = "kpi-help", ayuda))
}

formato_clp <- function(x) {
  if (is.na(x)) return("—")
  if (abs(x) >= 1e9) return(paste0("$", format(round(x / 1e9, 2), decimal.mark = ","), " mil MM"))
  paste0("$", format(round(x / 1e6, 1), decimal.mark = ","), " MM")
}

formato_pct <- function(x) ifelse(is.na(x), "—", paste0(format(round(100 * x, 1), decimal.mark = ","), "%"))

resumen_server <- function(id, datos, filtros) {
  moduleServer(id, function(input, output, session) {
    seleccion <- reactive({
      req(filtros$hay_datos())
      d <- datos$proyectos[datos$proyectos$escenario_id == filtros$escenario(), ]
      if (!identical(filtros$clasificacion(), "Todas")) d <- d[d$clasificacion_oficial == filtros$clasificacion(), ]
      if (!identical(filtros$proyecto(), "__ALL__")) d <- d[d$proyecto_id == filtros$proyecto(), ]
      d
    })

    output$estado_vacio <- renderUI({
      if (!filtros$hay_datos()) div(class = "empty-state", h2("No hay proyectos para este filtro"), p("DS01 se conserva como categoría oficial, pero no está representada en los archivos actuales."))
    })

    output$kpis <- renderUI({
      req(filtros$hay_datos()); d <- seleccion(); req(nrow(d) > 0)
      presupuesto <- sum(d$valor_presupuesto_referencia, na.rm = TRUE)
      compras <- sum(d$valor_compras, na.rm = TRUE)
      proxy <- sum(d$valor_consumo_proxy_referencia, na.rm = TRUE)
      lead <- weighted.mean(d$lead_time_medio_dias, pmax(d$recepciones, 1), na.rm = TRUE)
      trazabilidad <- weighted.mean(d$salidas_vinculadas_actividad_pct, pmax(d$salidas_bodega, 1), na.rm = TRUE)
      div(class = "kpi-grid",
          tarjeta_kpi("Proyectos", length(unique(d$proyecto_id)), "Dentro del filtro actual"),
          tarjeta_kpi("Materiales analizados", formato_clp(presupuesto), "Valor presupuestario de referencia"),
          tarjeta_kpi("Compra / presupuesto", formato_pct(compras / presupuesto), "Comparación simulada"),
          tarjeta_kpi("Consumo estimado / presupuesto", formato_pct(proxy / presupuesto), "Salidas trazables valorizadas"),
          tarjeta_kpi("Lead time medio", paste0(round(lead, 1), " días"), "Orden a recepción"),
          tarjeta_kpi("Salidas trazables", paste0(round(trazabilidad, 1), "%"), "Vinculadas con actividad"))
    })

    output$presupuesto_proyecto <- renderPlot({
      req(filtros$hay_datos()); d <- seleccion(); req(nrow(d) > 0)
      d <- d[order(d$valor_presupuesto_referencia), ]
      colores <- c(DS19 = "#00453B", DS49 = "#007866", DS01 = "#78BE20", Inmobiliaria = "#DC9637")
      par(mar = c(5, 12, 2, 1))
      barplot(d$valor_presupuesto_referencia / 1e9, names.arg = d$nombre, horiz = TRUE, las = 1,
              col = unname(colores[d$clasificacion_oficial]), border = NA,
              xlab = "Miles de millones de CLP")
    })

    output$comparacion_valores <- renderPlot({
      req(filtros$hay_datos()); d <- seleccion(); req(nrow(d) > 0)
      valores <- c(Presupuesto = sum(d$valor_presupuesto_referencia), Compra = sum(d$valor_compras),
                   `Consumo estimado` = sum(d$valor_consumo_proxy_referencia)) / 1e9
      par(mar = c(7, 4, 2, 1))
      posiciones <- barplot(
        valores,
        col = c("#00453B", "#007866", "#78BE20"),
        border = NA,
        ylab = "Miles de millones de CLP",
        las = 2,
        ylim = c(0, max(valores, na.rm = TRUE) * 1.16)
      )
      text(posiciones, valores, labels = paste0(format(round(valores, 2), decimal.mark = ","), " mil MM"), pos = 3, cex = 0.82, col = "#00453B", xpd = TRUE)
    })

    output$presupuesto_interpretacion <- renderUI({
      req(filtros$hay_datos()); d <- seleccion(); req(nrow(d) > 0)
      total <- sum(d$valor_presupuesto_referencia, na.rm = TRUE)
      principal <- d[which.max(d$valor_presupuesto_referencia), ]
      participacion <- if (total > 0) 100 * principal$valor_presupuesto_referencia / total else NA_real_
      texto <- if (nrow(d) == 1) {
        paste0(principal$nombre, " registra un presupuesto de referencia de ", formato_clp(total), ".")
      } else {
        paste0(principal$nombre, " concentra el mayor presupuesto de la selección: ", formato_clp(principal$valor_presupuesto_referencia), " (", round(participacion, 1), "% del total de ", formato_clp(total), ").")
      }
      interpretacion_grafico_ui(texto, "Los valores proceden de la sábana de materiales y Presto. Corresponden al conjunto de materiales incluido en el análisis y no necesariamente al presupuesto total de cada proyecto.")
    })

    output$comparacion_interpretacion <- renderUI({
      req(filtros$hay_datos()); d <- seleccion(); req(nrow(d) > 0)
      presupuesto <- sum(d$valor_presupuesto_referencia, na.rm = TRUE)
      compra <- sum(d$valor_compras, na.rm = TRUE)
      proxy <- sum(d$valor_consumo_proxy_referencia, na.rm = TRUE)
      escenario <- filtros$escenario()
      parametros <- switch(
        escenario,
        favorable = list(compra = 1.00, consumo = 0.95, cobertura = 0.95),
        base = list(compra = 1.05, consumo = 0.95, cobertura = 0.85),
        adverso = list(compra = 1.10, consumo = 0.90, cobertura = 0.70)
      )
      margen <- 100 * (parametros$compra - 1)
      regla_compra <- if (abs(margen) < 0.01) {
        "ordenar una cantidad equivalente al 100% de la cantidad presupuestada"
      } else {
        paste0("ordenar un ", format(round(margen, 1), decimal.mark = ","), "% adicional sobre la cantidad presupuestada como margen hipotético")
      }
      interpretacion_grafico_ui(
        paste0(
          "En el escenario ", escenario, " se decidió simular ", regla_compra,
          ". Valorizando las cantidades ordenadas con los precios unitarios de referencia Presto, el valor comprado equivale a ",
          formato_pct(compra / presupuesto), " del presupuesto. El consumo estimado representa ",
          formato_pct(proxy / presupuesto), " y la diferencia entre ambos valores es ", formato_clp(compra - proxy), "."
        ),
        "La diferencia no representa automáticamente pérdida, sobrecosto ni material desperdiciado. Puede incluir compras aún no consumidas y salidas que el indicador no logra vincular con una actividad. Es un resultado de las reglas del escenario y no evidencia real de la empresa."

      )
    })

    output$tabla_proyectos <- renderTable({
      req(filtros$hay_datos()); d <- seleccion()
      salida <- d[c("proyecto_id", "nombre", "clasificacion_oficial", "lead_time_medio_dias", "retraso_medio_actividad_dias", "salidas_vinculadas_actividad_pct")]
      names(salida) <- c("ID", "Proyecto", "Clasificación", "Lead time promedio (días)", "Retraso medio (días)", "Salidas trazables (%)")
      salida
    }, striped = TRUE, hover = TRUE, bordered = FALSE, digits = 1)
  })
}
