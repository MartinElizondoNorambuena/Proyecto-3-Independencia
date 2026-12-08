materiales_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "section-intro", h2("Materiales y tipologías"), p("Identifica concentraciones de valor sin mezclar unidades de medida incompatibles.")),
    bloque_bases_ui(
      "Bases utilizadas en esta pestaña",
      "Esta pestaña combina una ancla empresarial con resultados derivados de las bases operacionales simuladas.",
      ficha_base_ui(
        "Referencia presupuestaria Presto", list(clase = "real", etiqueta = "Dato empresarial procesado"),
        "Un recurso dentro de una partida, tipología y proyecto, con unidad, cantidad, precio e importe de referencia.",
        "Los códigos, unidades, cantidades, precios e importes provienen de la sábana de materiales y de Presto. Para el EDA se integraron por proyecto y se seleccionaron los materiales de mayor valor dentro de cada actividad; además se agregó un vínculo provisional con las actividades simuladas.",
        "Servir como referencia presupuestaria para comparar los materiales analizados con las compras y el consumo estimados.",
        list(
          list(texto = "Limbong et al. (2013) - presupuesto como entrada de MRP", url = "https://ejournal.unsrat.ac.id/index.php/jss/article/view/1434"),
          list(texto = "Widhiawati et al. (2022) - BOQ, cronograma y necesidades", url = "https://doi.org/10.24843/jits.2022.v26.i01.p09")
        ),
        "El precio Presto es una referencia presupuestaria; no equivale automáticamente a un precio efectivo de compra."
      ),
      ficha_base_ui(
        "Consumo analítico", list(clase = "derivado", etiqueta = "Derivada simulada"),
        "Un material por partida, tipología, proyecto y período con cantidades comparables dentro de la misma unidad.",
        "La cantidad presupuestada se distribuye según la actividad programada; la compra procede de las órdenes simuladas y el consumo estimado de salidas trazables. Los valores se expresan con precio de referencia para agregar materiales con unidades diferentes.",
        "Comparar presupuesto, compra y consumo estimado y responder la pregunta complementaria del Data Brief sin sumar cantidades incompatibles.",
        list(
          list(texto = "Güths et al. (2023) - comparación de presupuesto, compra y stock", url = "https://doi.org/10.46421/sibragec.v13i00.2600"),
          list(texto = "Ren, Anumba y Tah (2011) - trazabilidad del uso de materiales", url = "https://doi.org/10.1016/j.aei.2010.02.002")
        ),
        "Las razones observadas son consecuencia de una ejecución simulada y no constituyen diferencias empíricas de la constructora."
      )
    ),
    fluidRow(
      column(7, div(
        class = "chart-card",
        h3("¿Qué materiales concentran mayor presupuesto?"),
        plotOutput(ns("pareto"), height = 390),
        explicacion_grafico_ui(ns, "pareto_interpretacion", "Las barras ordenan los quince materiales con mayor valor presupuestario agregado dentro de los filtros actuales.")
      )),
      column(
        5,
        div(
          class = "chart-card",
          h3("Compra simulada y consumo estimado respecto del presupuesto"),
          plotOutput(ns("ratios"), height = 390),
          explicacion_grafico_ui(ns, "ratios_interpretacion", "Cada fila corresponde a una combinación de material y proyecto. El punto verde muestra la compra simulada y el punto amarillo el consumo estimado, ambos como porcentaje de la referencia presupuestaria. La línea vertical marca el 100%.", avanzada = TRUE)
        )
      )
    ),
    div(class = "table-card", h3("Materiales prioritarios"), downloadButton(ns("descargar"), "Descargar tabla"), tableOutput(ns("tabla_materiales"))),
    div(class = "table-card", h3("Tipologías recuperadas mediante cruce exacto"), tableOutput(ns("tabla_tipologias")))
  )
}

materiales_server <- function(id, datos, filtros) {
  moduleServer(id, function(input, output, session) {
    seleccion <- reactive({
      req(filtros$hay_datos())
      d <- datos$materiales[datos$materiales$escenario_id == filtros$escenario(), ]
      if (!identical(filtros$clasificacion(), "Todas")) d <- d[d$clasificacion_oficial == filtros$clasificacion(), ]
      if (!identical(filtros$proyecto(), "__ALL__")) d <- d[d$proyecto_id == filtros$proyecto(), ]
      d
    })
    output$pareto <- renderPlot({
      d <- seleccion(); req(nrow(d) > 0)
      total <- aggregate(valor_presupuesto_referencia ~ material_id, d, sum)
      total <- head(total[order(-total$valor_presupuesto_referencia), ], 15)
      total <- total[order(total$valor_presupuesto_referencia), ]
      par(mar = c(5, 8, 2, 1)); barplot(total$valor_presupuesto_referencia / 1e6, names.arg = total$material_id,
      horiz = TRUE, las = 1, col = "#007866", border = NA, xlab = "Millones de CLP")
    })
    output$ratios <- renderPlot({
      d <- seleccion(); req(nrow(d) > 0)
      top <- head(d[order(-d$valor_presupuesto_referencia), ], 12)
      top$etiqueta <- paste(top$proyecto_id, top$material_id, sep = " · ")
      top <- top[nrow(top):1, ]
      compra <- 100 * top$ratio_valor_compra_presupuesto
      consumo <- 100 * top$ratio_valor_proxy_presupuesto
      limite <- max(c(100, compra, consumo), na.rm = TRUE) * 1.12
      par(mar = c(5, 13, 2, 1))
      plot(
        NA, NA,
        xlim = c(0, limite), ylim = c(0.5, nrow(top) + 0.5),
        xlab = "Porcentaje de la referencia presupuestaria", ylab = "", yaxt = "n"
      )
      axis(2, at = seq_len(nrow(top)), labels = top$etiqueta, las = 1, cex.axis = 0.72)
      grid(nx = NA, ny = NULL, col = "#D6E5DF")
      abline(v = 100, lty = 2, col = "#858585")
      segments(compra, seq_len(nrow(top)), consumo, seq_len(nrow(top)), col = "#A7BDB6", lwd = 2)
      points(compra, seq_len(nrow(top)), pch = 19, col = "#007866", cex = 1.15)
      points(consumo, seq_len(nrow(top)), pch = 19, col = "#DC9637", cex = 1.15)
      legend("bottomright", c("Compra simulada", "Consumo estimado", "Referencia 100%"), col = c("#007866", "#DC9637", "#858585"), pch = c(19, 19, NA), lty = c(NA, NA, 2), bty = "n")
    })
    output$pareto_interpretacion <- renderUI({
      d <- seleccion(); req(nrow(d) > 0)
      total <- aggregate(valor_presupuesto_referencia ~ material_id, d, sum)
      total <- total[order(-total$valor_presupuesto_referencia), ]
      suma <- sum(total$valor_presupuesto_referencia, na.rm = TRUE)
      principal <- total[1, ]
      top5 <- sum(head(total$valor_presupuesto_referencia, 5), na.rm = TRUE)
      interpretacion_grafico_ui(
        paste0(principal$material_id, " concentra el mayor valor (", formato_clp(principal$valor_presupuesto_referencia), "). Los cinco primeros materiales reúnen ", round(100 * top5 / suma, 1), "% del presupuesto filtrado."),
        "El orden refleja valor monetario de referencia y no prioridad operativa ni criticidad."
      )
    })

    output$ratios_interpretacion <- renderUI({
      d <- seleccion(); req(nrow(d) > 0)
      d <- head(d[order(-d$valor_presupuesto_referencia), ], 12)
      compra <- 100 * d$ratio_valor_compra_presupuesto
      consumo <- 100 * d$ratio_valor_proxy_presupuesto
      req(any(is.finite(compra)) && any(is.finite(consumo)))
      brecha <- compra - consumo
      mayor <- d[which.max(abs(brecha)), ]
      escenario <- filtros$escenario()
      interpretacion_grafico_ui(
        paste0(
          "En estas ", nrow(d), " combinaciones de mayor valor, la compra simulada se ubica entre ",
          round(min(compra, na.rm = TRUE), 1), "% y ", round(max(compra, na.rm = TRUE), 1),
          "% de la referencia presupuestaria. El consumo estimado varía entre ",
          round(min(consumo, na.rm = TRUE), 1), "% y ", round(max(consumo, na.rm = TRUE), 1),
          "%. La mayor separación aparece en ", mayor$proyecto_id, " · ", mayor$material_id, "."
        ),
        paste0("La compra está determinada principalmente por la regla del escenario ", escenario, ". El gráfico permite comparar magnitudes, pero todavía no estudiar una relación empresarial entre ambas medidas.")
      )
    })

    output$tabla_materiales <- renderTable({
      d <- head(seleccion()[order(-seleccion()$valor_presupuesto_referencia), ], 20)
      d[c("proyecto_id", "material_id", "unidad_material", "valor_presupuesto_referencia", "ratio_valor_compra_presupuesto", "ratio_valor_proxy_presupuesto")]
    }, striped = TRUE, hover = TRUE, digits = 2)
    output$tabla_tipologias <- renderTable({
      d <- datos$tipologias[datos$tipologias$escenario_id == filtros$escenario(), ]
      if (!identical(filtros$clasificacion(), "Todas")) d <- d[d$clasificacion_oficial == filtros$clasificacion(), ]
      if (!identical(filtros$proyecto(), "__ALL__") && filtros$hay_datos()) d <- d[d$proyecto_id == filtros$proyecto(), ]
      head(d[c("proyecto_id", "tipologia_id", "actividades", "materiales", "valor_presupuesto_referencia", "ratio_valor_proxy_presupuesto")], 20)
    }, striped = TRUE, hover = TRUE, digits = 2)
    output$descargar <- downloadHandler(filename = function() paste0("materiales_", filtros$escenario(), ".csv"),
      content = function(file) write.csv(seleccion(), file, row.names = FALSE, fileEncoding = "UTF-8"))
  })
}
