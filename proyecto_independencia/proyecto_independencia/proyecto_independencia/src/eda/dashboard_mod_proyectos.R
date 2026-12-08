tabla_escenarios_ui <- function() {
  tags$table(
    class = "scenario-table",
    tags$thead(tags$tr(
      tags$th("Escenario"), tags$th("Retraso del avance"), tags$th("Lead time"), tags$th("Entregas parciales"), tags$th("Compra respecto del presupuesto")
    )),
    tags$tbody(
      tags$tr(tags$td(span(class = "scenario-dot scenario-dot-favorable"), "Favorable"), tags$td("0 semanas"), tags$td("3–7 días"), tags$td("10%"), tags$td("100%")),
      tags$tr(tags$td(span(class = "scenario-dot scenario-dot-base"), "Base"), tags$td("1 semana"), tags$td("5–14 días"), tags$td("25%"), tags$td("105%")),
      tags$tr(tags$td(span(class = "scenario-dot scenario-dot-adverso"), "Adverso"), tags$td("3 semanas"), tags$td("10–28 días"), tags$td("45%"), tags$td("110%"))
    )
  )
}
proyectos_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "section-intro", h2("Proyectos y avance"), p("Compara avance, retrasos y consumo dentro del alcance seleccionado.")),
    bloque_bases_ui(
      "Bases utilizadas en esta pestaña",
      "Abre cada ficha para conocer la lógica, el propósito y el respaldo de la simulación.",
      ficha_base_ui(
        "Programación de obra", list(clase = "simulado", etiqueta = "Simulada"),
        "Una actividad programada dentro de un proyecto, con fechas, duración, precedencia y peso.",
        "Se construyó una secuencia de actividades desde la jerarquía de partidas Presto, con calendario laboral, duraciones y precedencias explícitas. Representa una carta Gantt provisional.",
        "Crear el eje temporal necesario para distribuir necesidades de materiales y comparar plan con ejecución mientras no se recibe la Gantt empresarial.",
        list(
          list(texto = "Limbong et al. (2013) - MRP y programación", url = "https://ejournal.unsrat.ac.id/index.php/jss/article/view/1434"),
          list(texto = "Widhiawati et al. (2022) - MRP y cronograma", url = "https://doi.org/10.24843/jits.2022.v26.i01.p09")
        ),
        "La secuencia y las fechas responden a reglas reproducibles; no describen el cronograma real de Independencia."
      ),
      ficha_base_ui(
        "Avance de obra", list(clase = "simulado", etiqueta = "Simulada"),
        "Una medición de avance programado y observado para una actividad en una fecha de corte.",
        "El avance programado se deriva de la Gantt y sus pesos. El observado incorpora retrasos según escenario, conserva valores entre 0% y 100% y no se calcula directamente desde el consumo.",
        "Permitir estudiar diferencias entre plan y ejecución y preparar la pregunta principal sobre avance y consumo.",
        list(list(texto = "Konior y Szóstak (2020) - curvas S y control de avance", url = "https://doi.org/10.3390/app10062071")),
        "Los retrasos representan escenarios de sensibilidad, no desempeño observado de la empresa."
      ),
      ficha_base_ui(
        "Consumo analítico", list(clase = "derivado", etiqueta = "Derivada simulada"),
        "Un material, actividad, tipología, proyecto y período con cantidades presupuestada, comprada y de consumo estimado.",
        "Distribuye la referencia presupuestaria en períodos activos y reconoce como consumo estimado solo las salidas de bodega vinculadas con una actividad elegible.",
        "Construir una medida común y trazable para relacionar consumo y avance sin tratar toda salida de bodega como uso físico.",
        list(list(texto = "Ren, Anumba y Tah (2011) - trazabilidad entre planificación, inventario y uso", url = "https://doi.org/10.1016/j.aei.2010.02.002")),
        "El consumo estimado se construye con salidas trazables; incluso una salida vinculada puede corresponder a acopio en el frente de trabajo."
      )
    ),
    fluidRow(
      column(7, div(
        class = "chart-card",
        h3("¿Cómo evoluciona el avance de obra?"),
        plotOutput(ns("avance"), height = 380),
        explicacion_grafico_ui(ns, "avance_interpretacion", "Con un proyecto seleccionado se comparan las curvas programada y observada. Con varios proyectos se compara el último avance observado disponible.")
      )),
      column(5, div(
        class = "chart-card scenario-card",
        h3("¿Cómo se definieron los escenarios?"),
        p(class = "chart-how-to", "Estas condiciones se asignaron antes de generar los datos y se aplican a todos los proyectos. No son resultados observados de la empresa."),
        tabla_escenarios_ui(),
        p(class = "chart-caution", "Los filtros no modifican esta tabla porque resume la configuración fija de cada escenario.")
      ))
    ),
    div(
      class = "chart-card",
      h3("Avance de las actividades y consumo estimado"),
      plotOutput(ns("avance_consumo"), height = 390),
      explicacion_grafico_ui(ns, "avance_consumo_interpretacion", "Cada punto es una actividad. Hacia la derecha significa mayor avance; hacia arriba significa que una mayor parte de su presupuesto aparece como consumo estimado. Si los puntos subieran de izquierda a derecha habría una relación positiva clara.", avanzada = TRUE)
    ),
    div(class = "table-card", h3("Detalle por actividad"), downloadButton(ns("descargar"), "Descargar tabla"), tableOutput(ns("tabla")))
  )
}

proyectos_server <- function(id, datos, filtros) {
  moduleServer(id, function(input, output, session) {
    proyectos_actuales <- reactive({
      req(filtros$hay_datos())
      d <- datos$proyectos[datos$proyectos$escenario_id == filtros$escenario(), ]
      if (!identical(filtros$clasificacion(), "Todas")) d <- d[d$clasificacion_oficial == filtros$clasificacion(), ]
      if (!identical(filtros$proyecto(), "__ALL__")) d <- d[d$proyecto_id == filtros$proyecto(), ]
      d
    })
    actividades_actuales <- reactive({
      ids <- proyectos_actuales()$proyecto_id
      datos$actividades[
        datos$actividades$escenario_id == filtros$escenario() & datos$actividades$proyecto_id %in% ids,
      ]
    })

    output$avance <- renderPlot({
      d <- proyectos_actuales(); req(nrow(d) > 0)
      if (nrow(d) == 1) {
        serie <- datos$avance[datos$avance$escenario_id == filtros$escenario() & datos$avance$proyecto_id == d$proyecto_id[1], ]
        serie$fecha <- as.Date(serie$fecha)
        serie <- serie[order(serie$fecha), ]
        plot(serie$fecha, serie$avance_programado_pct, type = "l", lwd = 3, col = "#007866",
             ylim = c(0, 100), xlab = "Fecha", ylab = "Avance acumulado (%)")
        lines(serie$fecha, serie$avance_observado_pct, lwd = 3, col = "#DC9637")
        legend("topleft", c("Programado", "Observado"), col = c("#007866", "#DC9637"), lwd = 3, bty = "n")
      } else {
        d <- d[order(d$avance_observado_ultimo_pct), ]
        par(mar = c(5, 11, 2, 1))
        barplot(d$avance_observado_ultimo_pct, names.arg = d$nombre, horiz = TRUE, las = 1,
                col = "#007866", border = NA, xlim = c(0, 100), xlab = "Último avance observado disponible (%)")
      }
    })


    output$avance_consumo <- renderPlot({
      d <- actividades_actuales()
      d <- d[is.finite(d$avance_observado_pct) & is.finite(d$ratio_valor_proxy_presupuesto), ]
      req(nrow(d) > 0)
      plot(
        d$avance_observado_pct,
        100 * d$ratio_valor_proxy_presupuesto,
        pch = 19,
        col = rgb(0, 120, 102, 145, maxColorValue = 255),
        xlim = c(0, 100),
        xlab = "Avance observado de la actividad (%)",
        ylab = "Consumo estimado / presupuesto de la actividad (%)"
      )
      grid(col = "#D6E5DF")
      abline(v = 100, h = 100, lty = 2, col = "#858585")
      mtext(paste("Observaciones:", nrow(d), "actividades"), side = 3, adj = 1, cex = 0.8, col = "#4D4D4D")
    })

    output$avance_interpretacion <- renderUI({
      d <- proyectos_actuales(); req(nrow(d) > 0)
      if (nrow(d) == 1) {
        serie <- datos$avance[datos$avance$escenario_id == filtros$escenario() & datos$avance$proyecto_id == d$proyecto_id[1], ]
        serie$fecha_interpretacion <- as.Date(serie$fecha)
        validos <- serie[!is.na(serie$fecha_interpretacion) & is.finite(serie$avance_programado_pct) & is.finite(serie$avance_observado_pct), ]
        validos <- validos[order(validos$fecha_interpretacion), ]
        req(nrow(validos) > 0)
        ultimo <- validos[nrow(validos), ]
        brecha <- ultimo$avance_observado_pct - ultimo$avance_programado_pct
        texto <- paste0(d$nombre[1], " termina el período visible con ", round(ultimo$avance_observado_pct, 1), "% observado frente a ", round(ultimo$avance_programado_pct, 1), "% programado; la brecha es ", round(brecha, 1), " puntos porcentuales.")
      } else {
        mayor <- d[which.max(d$avance_observado_ultimo_pct), ]
        menor <- d[which.min(d$avance_observado_ultimo_pct), ]
        texto <- paste0("El mayor último avance observado corresponde a ", mayor$nombre, " (", round(mayor$avance_observado_ultimo_pct, 1), "%) y el menor a ", menor$nombre, " (", round(menor$avance_observado_ultimo_pct, 1), "%).")
      }
      interpretacion_grafico_ui(texto, "El avance observado es simulado y cambia con el escenario y los filtros seleccionados.")
    })


    output$avance_consumo_interpretacion <- renderUI({
      d <- actividades_actuales()
      d <- d[is.finite(d$avance_observado_pct) & is.finite(d$ratio_valor_proxy_presupuesto), ]
      req(nrow(d) > 1)
      rho <- suppressWarnings(cor(d$avance_observado_pct, d$ratio_valor_proxy_presupuesto, method = "spearman"))
      avance_min <- min(d$avance_observado_pct)
      avance_max <- max(d$avance_observado_pct)
      consumo_min <- 100 * min(d$ratio_valor_proxy_presupuesto)
      consumo_max <- 100 * max(d$ratio_valor_proxy_presupuesto)
      conclusion <- if (!is.finite(rho) || abs(rho) < 0.2) {
        "No se observa una relación clara: actividades con avances parecidos presentan niveles de consumo estimado muy distintos, y un mayor avance no viene acompañado sistemáticamente de mayor consumo."
      } else if (rho > 0) {
        "Se observa una tendencia general: las actividades más avanzadas tienden a mostrar una mayor proporción de consumo estimado, aunque los puntos mantienen dispersión."
      } else {
        "Se observa una tendencia inversa: las actividades más avanzadas tienden a mostrar una menor proporción de consumo estimado, aunque los puntos mantienen dispersión."
      }
      cobertura_ciclo <- if (avance_min > 30) {
        paste0(" Además, el gráfico solo contiene actividades entre ", round(avance_min, 1), "% y ", round(avance_max, 1), "% de avance; faltan etapas tempranas de la obra.")
      } else ""
      interpretacion_grafico_ui(
        paste0(conclusion, cobertura_ciclo, " El consumo estimado varía entre ", round(consumo_min, 1), "% y ", round(consumo_max, 1), "% del presupuesto."),
        paste0("La lectura es descriptiva. Se analizaron ", nrow(d), " actividades y el rho de Spearman fue ", format(round(rho, 2), decimal.mark = ","), ". Cuando lleguen datos reales será necesario incluir actividades desde el inicio hasta el cierre de la obra.")
      )
    })

    output$tabla <- renderTable({
      d <- actividades_actuales()[c("proyecto_id", "actividad_nombre", "duracion_plan_dias", "avance_programado_pct", "avance_observado_pct", "retraso_simulado_dias", "ratio_valor_proxy_presupuesto")]
      names(d) <- c("Proyecto", "Actividad", "Duración plan", "Avance programado", "Avance observado", "Retraso días", "Consumo estimado/presupuesto")
      head(d[order(-d$`Retraso días`), ], 20)
    }, striped = TRUE, hover = TRUE, digits = 2)
    output$descargar <- downloadHandler(
      filename = function() paste0("actividades_", filtros$escenario(), ".csv"),
      content = function(file) write.csv(actividades_actuales(), file, row.names = FALSE, fileEncoding = "UTF-8")
    )
  })
}
