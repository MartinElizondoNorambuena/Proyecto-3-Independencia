compras_bodega_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "section-intro", h2("Compras y bodega"), p("Revisa el flujo presupuesto → orden → recepción → bodega → consumo estimado.")),
    div(class = "method-alert order-line-help", strong("¿Qué es una línea de orden?"), p("Es cada renglón de una orden de compra destinado a un material específico. Por ejemplo, una misma orden podría incluir una línea para cemento y otra para acero. En la simulación actual se generó una orden por material y actividad; por eso cada orden contiene una sola línea identificada como línea 1.")),
    bloque_bases_ui(
      "Bases utilizadas en esta pestaña",
      "Las tres bases conservan eventos distintos para que la trazabilidad no confunda comprar, recibir y disponer de stock.",
      ficha_base_ui(
        "Órdenes de compra", list(clase = "simulado", etiqueta = "Simulada"),
        "Un renglón de una orden de compra asociado con un material, proyecto y proveedor.",
        "Se genera una orden por material y actividad, anticipada según el plazo del escenario. La cantidad parte de la referencia Presto y el precio unitario conserva el valor de Presto, sin variación aleatoria.",
        "Representar fecha de emisión, proveedor, cantidad, precio y valor para estudiar anticipación y abastecimiento.",
        list(
          list(texto = "Kar y Jha (2021) - factores asociados al lead time", url = "https://doi.org/10.1061/(ASCE)CO.1943-7862.0001998"),
          list(texto = "Güths et al. (2023) - integración de presupuesto, compras y stock", url = "https://doi.org/10.46421/sibragec.v13i00.2600")
        ),
        "La política de emisión y los proveedores son reglas provisionales; el precio unitario se conserva desde Presto."
      ),
      ficha_base_ui(
        "Recepciones", list(clase = "simulado", etiqueta = "Simulada"),
        "Una entrega asociada a una línea de orden.",
        "La fecha de recepción se obtiene desde la fecha comprometida y la desviación del escenario. Algunas órdenes se dividen en recepciones parciales que siempre se concilian con la cantidad ordenada.",
        "Separar el compromiso de compra de la llegada efectiva y calcular el lead time desde fechas trazables.",
        list(list(texto = "Ren, Anumba y Tah (2011) - seguimiento de recepción y uso", url = "https://doi.org/10.1016/j.aei.2010.02.002")),
        "Las probabilidades y fracciones de entrega parcial son escenarios, no frecuencias observadas."
      ),
      ficha_base_ui(
        "Movimientos de bodega", list(clase = "simulado", etiqueta = "Simulada"),
        "Un movimiento de un material en una bodega y fecha, con efecto sobre el saldo.",
        "Entradas, salidas, devoluciones, transferencias y ajustes se registran por separado; el saldo se reconstruye movimiento a movimiento y las transferencias se balancean.",
        "Evaluar disponibilidad, calidad del registro y cobertura de las salidas que pueden vincularse con una actividad.",
        list(
          list(texto = "Castillo Rodríguez et al. (2022) - gestión y control de materiales", url = "https://doi.org/10.7764/ric.00020.21"),
          list(texto = "Ren, Anumba y Tah (2011) - integración de inventario y uso", url = "https://doi.org/10.1016/j.aei.2010.02.002")
        ),
        "El saldo depende de un inventario inicial simulado y no debe interpretarse como existencias reales."
      )
    ),
    uiOutput(ns("kpis")),
    fluidRow(
      column(6, div(
        class = "chart-card",
        h3("¿Qué proyectos tienen mayor lead time?"),
        plotOutput(ns("lead"), height = 360),
        explicacion_grafico_ui(ns, "lead_interpretacion", "La longitud de la barra representa los días promedio transcurridos entre orden y recepción para cada proyecto filtrado.")
      )),
      column(6, div(
        class = "chart-card",
        h3("¿Qué tan trazables son las salidas?"),
        plotOutput(ns("traza"), height = 360),
        explicacion_grafico_ui(ns, "traza_interpretacion", "El porcentaje indica qué parte de las salidas simuladas conserva una actividad asociada y puede evaluarse como consumo estimado.")
      ))
    ),
    div(
      class = "chart-card",
      h3("Valor de la orden y tiempo de recepción"),
      plotOutput(ns("valor_lead"), height = 390),
      explicacion_grafico_ui(ns, "valor_lead_interpretacion", "Cada punto es una recepción. Hacia la derecha están las órdenes de mayor valor y hacia arriba las que demoraron más días. Verde indica recepción completa y naranjo entrega parcial. La escala horizontal comprime los montos para que órdenes pequeñas y grandes puedan verse juntas.", avanzada = TRUE)
    ),
    div(class = "table-card", h3("Detalle de compras y recepción"), downloadButton(ns("descargar"), "Descargar tabla"), tableOutput(ns("tabla")))
  )
}

compras_bodega_server <- function(id, datos, filtros) {
  moduleServer(id, function(input, output, session) {
    seleccion <- reactive({
      req(filtros$hay_datos())
      d <- datos$proyectos[datos$proyectos$escenario_id == filtros$escenario(), ]
      if (!identical(filtros$clasificacion(), "Todas")) d <- d[d$clasificacion_oficial == filtros$clasificacion(), ]
      if (!identical(filtros$proyecto(), "__ALL__")) d <- d[d$proyecto_id == filtros$proyecto(), ]
      d
    })
    recepciones_ordenes <- reactive({
      ids <- seleccion()$proyecto_id
      o <- datos$ordenes[datos$ordenes$escenario_id == filtros$escenario() & datos$ordenes$proyecto_id %in% ids, ]
      r <- datos$recepciones[datos$recepciones$escenario_id == filtros$escenario() & datos$recepciones$proyecto_id %in% ids, ]
      merge(
        r,
        o[c("escenario_id", "orden_id", "linea_id", "proyecto_id", "material_id", "valor_orden")],
        by = c("escenario_id", "orden_id", "linea_id", "proyecto_id", "material_id"),
        all.x = TRUE
      )
    })
    output$kpis <- renderUI({
      d <- seleccion(); req(nrow(d) > 0)
      div(class = "kpi-grid kpi-grid-four",
          tarjeta_kpi("Órdenes", format(sum(d$ordenes), big.mark = ".", decimal.mark = ",", scientific = FALSE), "Líneas simuladas"),
          tarjeta_kpi("Recepciones", format(sum(d$recepciones), big.mark = ".", decimal.mark = ",", scientific = FALSE), "Eventos simulados"),
          tarjeta_kpi("Entregas parciales", paste0(round(weighted.mean(d$entregas_parciales_pct, d$recepciones), 1), "%"), "Sobre recepciones"),
          tarjeta_kpi("Stock mínimo", round(min(d$stock_minimo), 2), "Saldo mínimo simulado"))
    })
    output$lead <- renderPlot({
      d <- seleccion(); req(nrow(d) > 0); d <- d[order(d$lead_time_medio_dias), ]
      par(mar = c(5, 11, 2, 1)); barplot(d$lead_time_medio_dias, names.arg = d$nombre, horiz = TRUE, las = 1,
      col = "#007866", border = NA, xlab = "Días promedio")
    })
    output$traza <- renderPlot({
      d <- seleccion(); req(nrow(d) > 0); d <- d[order(d$salidas_vinculadas_actividad_pct), ]
      par(mar = c(5, 11, 2, 1)); barplot(d$salidas_vinculadas_actividad_pct, names.arg = d$nombre, horiz = TRUE, las = 1,
      col = "#78BE20", border = NA, xlim = c(0, 100), xlab = "Salidas vinculadas con actividad (%)")
    })
    output$valor_lead <- renderPlot({
      d <- recepciones_ordenes()
      d <- d[is.finite(d$valor_orden) & d$valor_orden > 0 & is.finite(d$lead_time_dias), ]
      req(nrow(d) > 0)
      colores <- ifelse(d$entrega_parcial, "#DC9637", "#007866")
      plot(
        d$valor_orden,
        d$lead_time_dias,
        log = "x",
        pch = 19,
        col = grDevices::adjustcolor(colores, alpha.f = 0.58),
        xlab = "Valor de la orden (CLP, escala logarítmica)",
        ylab = "Lead time de la recepción (días)"
      )
      grid(col = "#D6E5DF")
      legend("topleft", c("Recepción completa", "Entrega parcial"), col = c("#007866", "#DC9637"), pch = 19, bty = "n")
      mtext(paste("Observaciones:", nrow(d), "recepciones"), side = 3, adj = 1, cex = 0.8, col = "#4D4D4D")
    })
    output$lead_interpretacion <- renderUI({
      d <- seleccion(); req(nrow(d) > 0)
      mayor <- d[which.max(d$lead_time_medio_dias), ]
      menor <- d[which.min(d$lead_time_medio_dias), ]
      texto <- if (nrow(d) == 1) {
        paste0(d$nombre[1], " presenta un lead time medio simulado de ", round(d$lead_time_medio_dias[1], 1), " días.")
      } else {
        paste0(mayor$nombre, " registra el mayor promedio (", round(mayor$lead_time_medio_dias, 1), " días) y ", menor$nombre, " el menor (", round(menor$lead_time_medio_dias, 1), " días), con una diferencia de ", round(mayor$lead_time_medio_dias - menor$lead_time_medio_dias, 1), " días.")
      }
      interpretacion_grafico_ui(texto, "Los plazos proceden del escenario simulado; deben recalibrarse cuando lleguen fechas reales.")
    })

    output$traza_interpretacion <- renderUI({
      d <- seleccion(); req(nrow(d) > 0)
      cobertura <- weighted.mean(d$salidas_vinculadas_actividad_pct, pmax(d$salidas_bodega, 1), na.rm = TRUE)
      menor <- d[which.min(d$salidas_vinculadas_actividad_pct), ]
      interpretacion_grafico_ui(
        paste0("La cobertura ponderada de la selección es ", round(cobertura, 1), "%. ", menor$nombre, " presenta la cobertura más baja (", round(menor$salidas_vinculadas_actividad_pct, 1), "%)."),
        "Una salida trazable continúa siendo una estimación: puede representar traslado o acopio antes del uso físico."
      )
    })

    output$valor_lead_interpretacion <- renderUI({
      d <- recepciones_ordenes()
      d <- d[is.finite(d$valor_orden) & d$valor_orden > 0 & is.finite(d$lead_time_dias), ]
      req(nrow(d) > 1)
      rho <- suppressWarnings(cor(log10(d$valor_orden), d$lead_time_dias, method = "spearman"))
      parcial <- d$lead_time_dias[d$entrega_parcial %in% TRUE]
      completa <- d$lead_time_dias[!(d$entrega_parcial %in% TRUE)]
      detalle <- if (length(parcial) > 0 && length(completa) > 0) {
        paste0(" La mediana es ", round(median(completa), 1), " días para recepciones completas y ", round(median(parcial), 1), " para parciales.")
      } else ""
      plazo_min <- min(d$lead_time_dias)
      plazo_max <- max(d$lead_time_dias)
      conclusion <- if (!is.finite(rho) || abs(rho) < 0.2) {
        paste0("No se observa que las órdenes de mayor valor demoren más en llegar. Tanto las órdenes pequeñas como las grandes presentan tiempos repartidos entre ", plazo_min, " y ", plazo_max, " días.")
      } else if (rho > 0) {
        "En la selección se aprecia que las órdenes de mayor valor tienden a demorarse más, aunque existen excepciones y dispersión."
      } else {
        "En la selección se aprecia que las órdenes de mayor valor tienden a demorarse menos, aunque existen excepciones y dispersión."
      }
      comparacion_entrega <- if (length(parcial) > 0 && length(completa) > 0) {
        diferencia <- median(parcial) - median(completa)
        if (abs(diferencia) < 1) {
          paste0(" Las recepciones completas y parciales tienen una mediana prácticamente igual: ", round(median(completa), 1), " y ", round(median(parcial), 1), " días, respectivamente.")
        } else {
          paste0(" La mediana es ", round(median(completa), 1), " días para recepciones completas y ", round(median(parcial), 1), " para parciales.")
        }
      } else ""
      interpretacion_grafico_ui(
        paste0(conclusion, comparacion_entrega),
        "En la simulación, el plazo fue definido principalmente por el escenario y no por el valor de la orden. Por eso este resultado sirve para revisar la lógica simulada, no para concluir cómo se comportan los proveedores reales.",
        paste0("Se analizaron ", nrow(d), " recepciones. Rho de Spearman entre valor de orden y lead time = ", format(round(rho, 2), decimal.mark = ","), ". La escala logarítmica solo cambia la visualización del eje horizontal.")
      )
    })

    output$tabla <- renderTable({
      d <- seleccion()[c("proyecto_id", "nombre", "ordenes", "recepciones", "lead_time_medio_dias", "entregas_parciales_pct", "salidas_vinculadas_actividad_pct", "stock_minimo")]
      names(d) <- c("ID", "Proyecto", "Órdenes", "Recepciones", "Lead time", "Entregas parciales (%)", "Salidas trazables (%)", "Stock mínimo")
      d
    }, striped = TRUE, hover = TRUE, digits = 2)
    output$descargar <- downloadHandler(filename = function() paste0("compras_bodega_", filtros$escenario(), ".csv"),
      content = function(file) write.csv(seleccion(), file, row.names = FALSE, fileEncoding = "UTF-8"))
  })
}
