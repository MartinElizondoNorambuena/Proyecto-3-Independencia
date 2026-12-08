# Módulos finales del dashboard: cinco pestañas y análisis reproducibles.
# Las pruebas y la regresión usan datos simulados autorizados. Sus resultados
# demuestran el procedimiento y no constituyen evidencia empírica de la empresa.

formato_numero <- function(x, digitos = 0) {
  if (!length(x) || !is.finite(x[1])) return("No disponible")
  format(round(x[1], digitos), big.mark = ".", decimal.mark = ",", scientific = FALSE, trim = TRUE)
}

formato_dinero <- function(x) {
  if (!length(x) || !is.finite(x[1])) return("No disponible")
  paste0("$", formato_numero(x / 1e6, 1), " MM")
}

homologar_unidad_material <- function(x) {
  original <- trimws(as.character(x))
  ascii <- iconv(original, from = "UTF-8", to = "ASCII//TRANSLIT")
  clave <- toupper(gsub("[[:space:]]+", " ", ascii))
  equivalencias <- c(GALON = "Galón", GALONES = "Galón", JUEGO = "Juego",
                     KG = "kg", M2 = "m²", M3 = "m³", DIA = "Día", GLOBAL = "Global")
  salida <- unname(equivalencias[clave])
  salida[is.na(salida)] <- clave[is.na(salida)]
  salida[is.na(original) | !nzchar(original)] <- NA_character_
  salida
}

kpi_ui <- function(etiqueta, valor, ayuda = NULL) {
  div(class = "kpi-card", span(class = "kpi-label", etiqueta),
      span(class = "kpi-value", valor),
      if (!is.null(ayuda) && nzchar(ayuda)) span(class = "kpi-help", ayuda))
}

aviso_simulacion_ui <- function() {
  div(class = "simulation-banner",
      strong("Resultados metodológicos con datos simulados"),
      p("Las pruebas, coeficientes y métricas permiten demostrar el flujo analítico y reconocer qué registros operacionales son prioritarios para su aplicación."))
}

filtrar_por_panel <- function(tabla, filtros, datos) {
  if (is.null(tabla) || !nrow(tabla) || !isTRUE(filtros$hay_datos())) return(tabla[0, , drop = FALSE])
  salida <- tabla
  if ("escenario_id" %in% names(salida)) salida <- salida[salida$escenario_id == filtros$escenario(), , drop = FALSE]
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  if (!"clasificacion_oficial" %in% names(salida) && "proyecto_id" %in% names(salida)) {
    salida <- merge(salida, catalogo, by = "proyecto_id", all.x = TRUE)
  }
  if (!identical(filtros$clasificacion(), "Todas") && "clasificacion_oficial" %in% names(salida)) {
    salida <- salida[salida$clasificacion_oficial == filtros$clasificacion(), , drop = FALSE]
  }
  if (!identical(filtros$proyecto(), "__ALL__") && "proyecto_id" %in% names(salida)) {
    salida <- salida[salida$proyecto_id == filtros$proyecto(), , drop = FALSE]
  }
  if ("unidad_material" %in% names(salida)) salida$unidad_material <- homologar_unidad_material(salida$unidad_material)
  salida
}

construir_comparacion <- function(datos) {
  presupuesto <- aggregate(cantidad_referencia ~ proyecto_id + material_id + unidad_material,
                           datos$maestro_presupuesto, sum, na.rm = TRUE)
  names(presupuesto)[4] <- "presupuesto"
  compras <- aggregate(cantidad_ordenada ~ escenario_id + proyecto_id + material_id + unidad_material,
                       datos$ordenes, sum, na.rm = TRUE)
  names(compras)[5] <- "compra"
  consumo <- aggregate(cantidad_observada_proxy_periodo ~ escenario_id + proyecto_id + material_id + unidad_material,
                       datos$consumo, sum, na.rm = TRUE)
  names(consumo)[5] <- "consumo_estimado"
  salida <- merge(compras, consumo,
                  by = c("escenario_id", "proyecto_id", "material_id", "unidad_material"), all = TRUE)
  salida <- merge(salida, presupuesto,
                  by = c("proyecto_id", "material_id", "unidad_material"), all.x = TRUE)
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  salida <- merge(salida, catalogo, by = "proyecto_id", all.x = TRUE)
  descripcion <- unique(datos$maestro_presupuesto[c("material_id", "material_descripcion")])
  descripcion <- descripcion[!duplicated(descripcion$material_id), ]
  merge(salida, descripcion, by = "material_id", all.x = TRUE)
}

agregar_resumen_asof <- function(panel, eventos, claves, fecha_evento,
                                 acumuladas = character(), ultimas = character(),
                                 ventanas = list(), incluir_mismo_dia = FALSE,
                                 valores_sin_evento = list()) {
  # Alinea eventos con cada período usando solo información ocurrida hasta su corte.
  nombres_salida <- unique(c(names(acumuladas), names(ultimas), names(ventanas)))
  for (nombre in names(acumuladas)) panel[[nombre]] <- 0
  for (nombre in names(ventanas)) panel[[nombre]] <- 0
  for (nombre in names(ultimas)) {
    fuente <- unname(ultimas[[nombre]])
    defecto <- valores_sin_evento[[nombre]]
    if (is.null(defecto)) defecto <- if (is.numeric(eventos[[fuente]])) NA_real_ else "Sin registro previo"
    panel[[nombre]] <- rep(defecto, nrow(panel))
  }
  if (!nrow(panel) || is.null(eventos) || !nrow(eventos)) return(panel)

  crear_clave <- function(tabla, columnas) {
    partes <- lapply(tabla[columnas], function(x) {
      valor <- as.character(x)
      valor[is.na(valor)] <- "<SIN_DATO>"
      gsub("\r|\n", " ", valor)
    })
    do.call(paste, c(partes, sep = "\034"))
  }
  clave_panel <- crear_clave(panel, claves)
  clave_eventos <- crear_clave(eventos, claves)
  grupos_panel <- split(seq_len(nrow(panel)), clave_panel)
  grupos_eventos <- split(seq_len(nrow(eventos)), clave_eventos)
  fecha_panel_num <- as.numeric(as.Date(panel$periodo))
  fecha_eventos <- as.Date(eventos[[fecha_evento]])
  fecha_evento_num <- as.numeric(fecha_eventos)

  for (clave in names(grupos_panel)) {
    filas_panel <- grupos_panel[[clave]]
    filas_evento <- grupos_eventos[[clave]]
    if (is.null(filas_evento) || !length(filas_evento)) next
    orden <- order(fecha_evento_num[filas_evento], filas_evento, na.last = NA)
    filas_evento <- filas_evento[orden]
    fechas <- fecha_evento_num[filas_evento]
    disponibles <- is.finite(fechas)
    filas_evento <- filas_evento[disponibles]
    fechas <- fechas[disponibles]
    if (!length(filas_evento)) next

    corte <- fecha_panel_num[filas_panel] - if (incluir_mismo_dia) 0 else 1e-7
    ultimo <- findInterval(corte, fechas)
    cums <- lapply(acumuladas, function(fuente) {
      valor <- suppressWarnings(as.numeric(eventos[[fuente]][filas_evento]))
      valor[!is.finite(valor)] <- 0
      cumsum(valor)
    })
    nombres_cum <- names(acumuladas)
    for (j in seq_along(nombres_cum)) {
      indice <- ultimo
      resultado <- numeric(length(indice))
      disponibles_indice <- indice > 0
      resultado[disponibles_indice] <- cums[[j]][indice[disponibles_indice]]
      panel[[nombres_cum[j]]][filas_panel] <- resultado
    }
    for (nombre in names(ultimas)) {
      fuente <- unname(ultimas[[nombre]])
      valor <- eventos[[fuente]][filas_evento]
      indice_valido <- ultimo > 0
      if (any(indice_valido)) panel[[nombre]][filas_panel[indice_valido]] <- valor[ultimo[indice_valido]]
    }
    for (nombre in names(ventanas)) {
      especificacion <- ventanas[[nombre]]
      fuente <- especificacion$fuente
      dias <- especificacion$dias
      valor <- suppressWarnings(as.numeric(eventos[[fuente]][filas_evento]))
      valor[!is.finite(valor)] <- 0
      acumulado <- cumsum(valor)
      anterior <- findInterval(corte - dias, fechas)
      resultado <- numeric(length(ultimo))
      disponibles_indice <- ultimo > 0
      resultado[disponibles_indice] <- acumulado[ultimo[disponibles_indice]] - acumulado[anterior[disponibles_indice]]
      panel[[nombre]][filas_panel] <- resultado
    }
  }
  panel
}

construir_modelado <- function(datos) {
  consumo <- datos$consumo
  consumo$partida_id <- NULL
  consumo$tipologia_id <- NULL
  avance <- datos$avance_simulada
  names(avance)[names(avance) == "fecha_corte"] <- "periodo"
  claves <- c("escenario_id", "proyecto_id", "actividad_id", "periodo")
  base <- merge(consumo, avance[c(claves, "avance_programado_pct", "avance_observado_pct", "retraso_simulado_dias")],
                by = claves, all = FALSE)

  presupuesto <- datos$maestro_presupuesto[c("proyecto_id", "actividad_id", "material_id", "unidad_material",
    "partida_id", "tipologia_id", "material_descripcion", "cantidad_referencia",
    "precio_unitario_referencia", "importe_referencia")]
  names(presupuesto)[names(presupuesto) == "partida_id"] <- "partida_maestro"
  names(presupuesto)[names(presupuesto) == "tipologia_id"] <- "tipologia_maestro"
  base <- merge(base, presupuesto,
                by = c("proyecto_id", "actividad_id", "material_id", "unidad_material"), all.x = TRUE)

  programacion <- datos$programacion[c("proyecto_id", "actividad_id", "partida_id", "tipologia_id",
    "actividad_nombre", "fecha_inicio_plan", "fecha_fin_plan", "duracion_plan_dias", "predecesoras", "peso_actividad")]
  names(programacion)[names(programacion) == "partida_id"] <- "partida_programacion"
  names(programacion)[names(programacion) == "tipologia_id"] <- "tipologia_programacion"
  base <- merge(base, programacion, by = c("proyecto_id", "actividad_id"), all.x = TRUE)
  elegir_valor <- function(principal, respaldo) {
    principal <- as.character(principal); respaldo <- as.character(respaldo)
    ifelse(is.na(principal) | !nzchar(trimws(principal)), respaldo, principal)
  }
  base$partida_id <- elegir_valor(base$partida_maestro, base$partida_programacion)
  base$tipologia_id <- elegir_valor(base$tipologia_maestro, base$tipologia_programacion)
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  base <- merge(base, catalogo, by = "proyecto_id", all.x = TRUE)
  base$periodo <- as.Date(base$periodo)
  base$fecha_inicio_plan <- as.Date(base$fecha_inicio_plan)
  base$fecha_fin_plan <- as.Date(base$fecha_fin_plan)
  # Códigos y categorías se modelan como factores, aunque la fuente los haya
  # almacenado como números; el código no tiene una distancia cuantitativa.
  for (variable in c("proyecto_id", "material_id", "actividad_id", "partida_id", "tipologia_id",
                     "clasificacion_oficial", "unidad_material")) {
    if (variable %in% names(base)) base[[variable]] <- factor(trimws(as.character(base[[variable]])))
  }
  base <- base[order(base$escenario_id, base$proyecto_id, base$actividad_id,
                     base$material_id, base$unidad_material, base$periodo), ]

  grupos <- interaction(base$escenario_id, base$proyecto_id, base$actividad_id,
                        base$material_id, base$unidad_material, drop = TRUE)
  base$avance_incremental_pct <- ave(base$avance_observado_pct, grupos,
                                     FUN = function(x) pmax(0, c(x[1], diff(x))))
  totales <- ave(base$cantidad_presupuestada_periodo,
                 interaction(base$escenario_id, base$proyecto_id, base$actividad_id,
                             base$material_id, base$unidad_material, drop = TRUE),
                 FUN = function(x) sum(x, na.rm = TRUE))
  base$consumo_pct_requerimiento <- ifelse(totales > 0,
    100 * base$cantidad_observada_proxy_periodo / totales, NA_real_)
  base$presupuesto_pct_periodo <- ifelse(totales > 0,
    100 * base$cantidad_presupuestada_periodo / totales, NA_real_)
  base$tiempo_serie_dias <- as.numeric(base$periodo - min(base$periodo, na.rm = TRUE))
  base$mes_periodo <- factor(format(base$periodo, "%m"), levels = sprintf("%02d", 1:12),
                             labels = c("Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"))
  base$dias_desde_inicio_actividad <- as.numeric(base$periodo - base$fecha_inicio_plan)
  base$dias_hasta_fin_plan <- as.numeric(base$fecha_fin_plan - base$periodo)
  texto_predecesoras <- as.character(base$predecesoras)
  texto_predecesoras[is.na(texto_predecesoras)] <- ""
  base$n_predecesoras <- vapply(strsplit(texto_predecesoras, "[;,|]+"),
    function(x) sum(nzchar(trimws(x))), integer(1))
  base$tiene_predecesora <- factor(ifelse(base$n_predecesoras > 0, "Sí", "No"), levels = c("No", "Sí"))

  # Órdenes: fecha, proveedor y precio solo se usan desde la fecha de orden.
  ordenes <- datos$ordenes
  ordenes$fecha_evento <- as.Date(ordenes$fecha_orden)
  ordenes$evento_uno <- 1
  ordenes$plazo_comprometido_dias <- as.numeric(as.Date(ordenes$fecha_comprometida) - ordenes$fecha_evento)
  ordenes$fecha_evento_num <- as.numeric(ordenes$fecha_evento)
  base <- agregar_resumen_asof(base, ordenes,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material", "actividad_id"), "fecha_evento",
    acumuladas = c(cantidad_ordenada_acumulada = "cantidad_ordenada", valor_orden_acumulado = "valor_orden",
                   ordenes_previas = "evento_uno", suma_plazo_comprometido = "plazo_comprometido_dias"),
    ultimas = c(precio_compra_ultimo = "precio_unitario_compra", proveedor_ultimo = "proveedor_id",
                fecha_ultima_orden_num = "fecha_evento_num"),
    incluir_mismo_dia = TRUE,
    valores_sin_evento = list(precio_compra_ultimo = 0, proveedor_ultimo = "Sin compra previa"))
  base$precio_compra_promedio_acumulado <- ifelse(base$cantidad_ordenada_acumulada > 0,
    base$valor_orden_acumulado / base$cantidad_ordenada_acumulada, 0)
  base$plazo_comprometido_promedio <- ifelse(base$ordenes_previas > 0,
    base$suma_plazo_comprometido / base$ordenes_previas, 0)
  base$dias_desde_ultima_orden <- ifelse(is.finite(base$fecha_ultima_orden_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultima_orden_num), 0)
  base$proveedor_ultimo <- factor(base$proveedor_ultimo)

  # Recepciones: se consideran solo las recibidas antes del período analizado.
  recepciones <- datos$recepciones
  recepciones$fecha_evento <- as.Date(recepciones$fecha_recepcion)
  recepciones$evento_uno <- 1
  recepciones$entrega_parcial_uno <- as.numeric(tolower(as.character(recepciones$entrega_parcial)) %in% c("true", "1", "sí", "si"))
  recepciones$fecha_evento_num <- as.numeric(recepciones$fecha_evento)
  base <- agregar_resumen_asof(base, recepciones,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material"), "fecha_evento",
    acumuladas = c(cantidad_recibida_acumulada = "cantidad_recibida", suma_lead_time_previo = "lead_time_dias",
                   recepciones_previas = "evento_uno", entregas_parciales_previas = "entrega_parcial_uno"),
    ultimas = c(fecha_ultima_recepcion_num = "fecha_evento_num"),
    incluir_mismo_dia = FALSE)
  base$lead_time_promedio_previo <- ifelse(base$recepciones_previas > 0,
    base$suma_lead_time_previo / base$recepciones_previas, 0)
  base$proporcion_entregas_parciales_previas <- ifelse(base$recepciones_previas > 0,
    base$entregas_parciales_previas / base$recepciones_previas, 0)
  base$tiene_recepcion_previa <- factor(ifelse(base$recepciones_previas > 0, "Sí", "No"), levels = c("No", "Sí"))
  base$dias_desde_ultima_recepcion <- ifelse(is.finite(base$fecha_ultima_recepcion_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultima_recepcion_num), 0)

  # Bodega: saldos y movimientos estrictamente anteriores, nunca la salida del período respuesta.
  movimientos <- datos$movimientos
  movimientos$fecha_evento <- as.Date(substr(as.character(movimientos$fecha_movimiento), 1, 10))
  movimientos$evento_uno <- 1
  proxy <- tolower(as.character(movimientos$es_consumo_proxy)) %in% c("true", "1", "sí", "si")
  movimientos$consumo_proxy_evento <- ifelse(proxy, as.numeric(movimientos$cantidad_movimiento), 0)
  movimientos$entrada_compra_evento <- ifelse(movimientos$tipo_movimiento == "entrada_compra", as.numeric(movimientos$cantidad_movimiento), 0)
  movimientos$cantidad_movimiento_num <- as.numeric(movimientos$cantidad_movimiento)
  movimientos$fecha_evento_num <- as.numeric(movimientos$fecha_evento)
  base <- agregar_resumen_asof(base, movimientos,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material"), "fecha_evento",
    acumuladas = c(movimientos_previos = "evento_uno"),
    ultimas = c(saldo_stock_previo = "saldo_stock", tipo_movimiento_previo = "tipo_movimiento",
                bodega_ultima = "bodega_id", fecha_ultimo_movimiento_num = "fecha_evento_num"),
    ventanas = list(consumo_proxy_28d_previo = list(fuente = "consumo_proxy_evento", dias = 28),
                    entradas_bodega_28d_previas = list(fuente = "entrada_compra_evento", dias = 28),
                    cantidad_movimientos_28d = list(fuente = "cantidad_movimiento_num", dias = 28),
                    movimientos_28d = list(fuente = "evento_uno", dias = 28)),
    incluir_mismo_dia = FALSE,
    valores_sin_evento = list(saldo_stock_previo = 0, tipo_movimiento_previo = "Sin movimiento previo"))
  base$dias_desde_ultimo_movimiento <- ifelse(is.finite(base$fecha_ultimo_movimiento_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultimo_movimiento_num), 0)
  base$tipo_movimiento_previo <- factor(base$tipo_movimiento_previo)
  base$bodega_ultima <- factor(base$bodega_ultima)
  base
}

etiquetas_predictoras <- c(
  avance_incremental_pct = "Avance incremental del período",
  avance_programado_pct = "Avance programado acumulado",
  avance_observado_pct = "Avance observado acumulado",
  retraso_simulado_dias = "Días de atraso de la actividad",
  presupuesto_pct_periodo = "Presupuesto asignado al período",
  cantidad_presupuestada_periodo = "Cantidad presupuestada en el período",
  cantidad_comprada_periodo = "Cantidad comprada en el período",
  precio_unitario_referencia = "Precio unitario presupuestado",
  importe_referencia = "Importe presupuestado del material y actividad",
  duracion_plan_dias = "Duración planificada de la actividad",
  peso_actividad = "Peso relativo de la actividad en la programación",
  tiene_predecesora = "La actividad tiene una actividad predecesora",
  n_predecesoras = "Número de actividades predecesoras",
  dias_desde_inicio_actividad = "Días desde el inicio planificado de la actividad",
  dias_hasta_fin_plan = "Días hasta el término planificado",
  tiempo_serie_dias = "Tiempo transcurrido desde el inicio de la serie",
  mes_periodo = "Mes del período",
  proyecto_id = "Proyecto (código como categoría)",
  clasificacion_oficial = "Clasificación oficial del proyecto",
  unidad_material = "Unidad de medida del material",
  material_id = "Material (código como categoría)",
  actividad_id = "Actividad (código como categoría)",
  partida_id = "Partida presupuestaria",
  tipologia_id = "Tipología del proyecto",
  cantidad_ordenada_acumulada = "Cantidad ordenada acumulada hasta el período",
  valor_orden_acumulado = "Valor de órdenes acumulado hasta el período",
  precio_compra_ultimo = "Precio de compra de la última orden conocida",
  precio_compra_promedio_acumulado = "Precio promedio ponderado de compra hasta el período",
  plazo_comprometido_promedio = "Plazo comprometido promedio de las órdenes conocidas",
  ordenes_previas = "Número de órdenes conocidas hasta el período",
  dias_desde_ultima_orden = "Días desde la última orden conocida",
  proveedor_ultimo = "Último proveedor conocido",
  cantidad_recibida_acumulada = "Cantidad recibida acumulada antes del período",
  lead_time_promedio_previo = "Plazo promedio de entrega en recepciones previas",
  proporcion_entregas_parciales_previas = "Proporción de recepciones parciales previas",
  recepciones_previas = "Número de recepciones previas",
  dias_desde_ultima_recepcion = "Días desde la última recepción previa",
  tiene_recepcion_previa = "Existe una recepción previa",
  saldo_stock_previo = "Stock disponible antes del período",
  consumo_proxy_28d_previo = "Consumo registrado en los 28 días previos",
  entradas_bodega_28d_previas = "Entradas de compra en los 28 días previos",
  cantidad_movimientos_28d = "Cantidad movida en bodega durante los 28 días previos",
  movimientos_28d = "Número de movimientos en los 28 días previos",
  movimientos_previos = "Número de movimientos previos acumulados",
  tipo_movimiento_previo = "Tipo del último movimiento previo",
  bodega_ultima = "Bodega del último movimiento previo",
  dias_desde_ultimo_movimiento = "Días desde el último movimiento previo"
)

fuentes_predictoras <- c(
  avance_incremental_pct="Avance de obra",avance_programado_pct="Avance de obra",avance_observado_pct="Avance de obra",retraso_simulado_dias="Avance de obra",
  presupuesto_pct_periodo="Consumo analítico / Presto",cantidad_presupuestada_periodo="Consumo analítico",cantidad_comprada_periodo="Órdenes resumidas por período",
  precio_unitario_referencia="Presto",importe_referencia="Presto",duracion_plan_dias="Programación de obra",peso_actividad="Programación de obra",
  tiene_predecesora="Programación de obra",n_predecesoras="Programación de obra",dias_desde_inicio_actividad="Programación de obra",dias_hasta_fin_plan="Programación de obra",
  tiempo_serie_dias="Calendario",mes_periodo="Calendario",proyecto_id="Maestro de proyectos",clasificacion_oficial="Maestro de proyectos",unidad_material="Presto / maestro de materiales",
  material_id="Presto / maestro de materiales",actividad_id="Programación de obra",partida_id="Presto / programación",tipologia_id="Presto / maestro de proyectos",
  cantidad_ordenada_acumulada="Órdenes de compra",valor_orden_acumulado="Órdenes de compra",precio_compra_ultimo="Órdenes de compra",
  precio_compra_promedio_acumulado="Órdenes de compra",plazo_comprometido_promedio="Órdenes de compra",ordenes_previas="Órdenes de compra",
  dias_desde_ultima_orden="Órdenes de compra",proveedor_ultimo="Órdenes de compra",cantidad_recibida_acumulada="Recepciones",
  lead_time_promedio_previo="Recepciones",proporcion_entregas_parciales_previas="Recepciones",recepciones_previas="Recepciones",
  dias_desde_ultima_recepcion="Recepciones",tiene_recepcion_previa="Recepciones",saldo_stock_previo="Movimientos de bodega",
  consumo_proxy_28d_previo="Movimientos de bodega, con rezago",entradas_bodega_28d_previas="Movimientos de bodega",
  cantidad_movimientos_28d="Movimientos de bodega",movimientos_28d="Movimientos de bodega",movimientos_previos="Movimientos de bodega",
  tipo_movimiento_previo="Movimientos de bodega",bodega_ultima="Movimientos de bodega",dias_desde_ultimo_movimiento="Movimientos de bodega"
)

evaluar_predictoras_eda <- function(entrenamiento, datos_futuros = list()) {
  respuesta <- entrenamiento$consumo_pct_requerimiento
  filas <- lapply(names(etiquetas_predictoras), function(variable) {
    if (!variable %in% names(entrenamiento)) {
      return(data.frame(
        variable_id = variable, Variable = unname(etiquetas_predictoras[variable]),
        Fuente = unname(fuentes_predictoras[variable]), Tipo = "No disponible", N_valido = 0L,
        Faltantes_pct = 100, Evidencia = "Columna no disponible en esta selección",
        Fuerza = NA_real_, Criterio = "No disponible",
        `Candidata para selección` = "No", Elegibilidad = "No disponible",
        Tratamiento_faltantes = "No disponible", check.names = FALSE
      ))
    }
    x <- entrenamiento[[variable]]
    categorica <- is.factor(x) || is.character(x) || is.logical(x)
    if (categorica) {
      x_original <- as.character(x)
      x_original[!is.na(x_original) & !nzchar(trimws(x_original))] <- NA_character_
      validos <- !is.na(x_original) & is.finite(respuesta)
      x <- x_original
      x[is.na(x)] <- "Dato no informado"
      niveles <- if (length(x)) nlevels(droplevels(factor(x[is.finite(respuesta)]))) else 0L
      fuerza <- NA_real_
      if (sum(validos) >= 20 && niveles >= 2 && any(validos)) {
        y <- respuesta[validos]
        grupo <- droplevels(factor(x[validos]))
        n_grupo <- table(grupo)
        media_grupo <- tapply(y, grupo, mean)
        suma_total <- sum((y - mean(y))^2)
        if (suma_total > 0) fuerza <- sum(as.numeric(n_grupo) * (media_grupo - mean(y))^2) / suma_total
      }
      evidencia <- if (is.finite(fuerza)) paste0("R² descriptivo entre categorías = ", formato_numero(fuerza, 3), "; ", niveles, " categorías") else paste0(niveles, " categorías; asociación no calculable")
      tipo <- "Categórica"
      varia <- niveles >= 2
      niveles_futuros <- unique(unlist(lapply(datos_futuros, function(d) {
        if (variable %in% names(d)) as.character(d[[variable]]) else character(0)
      }), use.names = FALSE))
      niveles_entrena <- unique(as.character(x[validos]))
      n_nuevos <- length(setdiff(niveles_futuros[!is.na(niveles_futuros)], niveles_entrena))
      faltantes_pct <- if (length(x_original)) 100 * mean(is.na(x_original) & is.finite(respuesta)) else 100
      tratamiento_faltantes <- if (faltantes_pct > 0) "Para el modelo: categoría 'Dato no informado'; el EDA conserva el vacío" else "Sin datos ausentes en la muestra del EDA"
    } else {
      x_original <- suppressWarnings(as.numeric(x))
      validos <- is.finite(x_original) & is.finite(respuesta)
      rho <- if (sum(validos) >= 20 && length(unique(x_original[validos])) >= 2)
        suppressWarnings(cor(x_original[validos], respuesta[validos], method = "spearman")) else NA_real_
      fuerza <- if (is.finite(rho)) abs(rho) else NA_real_
      evidencia <- if (is.finite(rho)) paste0("rho de Spearman = ", formato_numero(rho, 3)) else "Sin variación suficiente para resumir asociación"
      tipo <- "Cuantitativa"
      varia <- length(unique(x_original[validos])) >= 2
      n_nuevos <- 0L
      faltantes_pct <- if (length(x_original)) 100 * mean(!is.finite(x_original) & is.finite(respuesta)) else 100
      tratamiento_faltantes <- if (faltantes_pct > 0) "Para el modelo: mediana de la muestra de ajuste; el EDA conserva el vacío" else "Sin datos ausentes en la muestra del EDA"
    }
    elegible <- sum(validos) >= 20 && varia
    data.frame(
      variable_id = variable, Variable = unname(etiquetas_predictoras[variable]),
      Fuente = unname(fuentes_predictoras[variable]), Tipo = tipo, N_valido = sum(validos),
      Faltantes_pct = faltantes_pct, Evidencia = evidencia,
      Fuerza = fuerza,
      Criterio = "EDA descriptivo; sin corte univariado",
      `Candidata para selección` = if (elegible) "Sí" else "No",
      Elegibilidad = if (elegible && n_nuevos > 0) paste0("Candidata; ",n_nuevos," categorías no aparecen en la muestra inicial de revisión") else if (elegible) "Candidata" else if (sum(validos) < 20) "Menos de 20 observaciones válidas" else "Sin variación en la muestra del EDA",
      Tratamiento_faltantes = tratamiento_faltantes,
      check.names = FALSE
    )
  })
  do.call(rbind, filas)
}

evaluar_eda_temporal <- function(base) {
  necesarias <- c("consumo_pct_requerimiento", "periodo")
  if (is.null(base) || !nrow(base) || !all(necesarias %in% names(base))) return(NULL)
  base <- base[complete.cases(base[necesarias]) & is.finite(base$consumo_pct_requerimiento), , drop=FALSE]
  fechas <- sort(unique(as.Date(base$periodo)))
  if (nrow(base) < 20 || length(fechas) < 2) return(NULL)
  corte <- fechas[max(1L, floor(length(fechas) * .70))]
  entrenamiento <- base[as.Date(base$periodo) <= corte,,drop=FALSE]
  futuro <- base[as.Date(base$periodo) > corte,,drop=FALSE]
  if (nrow(entrenamiento) < 20) return(NULL)
  evaluar_predictoras_eda(entrenamiento, list(futuro))
}

preparar_predictoras_modelo <- function(entrenamiento, validacion, prueba, candidatas) {
  medianas <- list()
  categoricas <- character()
  conjuntos <- list(entrenamiento, validacion, prueba)
  for (variable in candidatas) {
    es_categorica <- is.factor(entrenamiento[[variable]]) || is.character(entrenamiento[[variable]]) || is.logical(entrenamiento[[variable]])
    if (es_categorica) {
      categoricas <- c(categoricas, variable)
      for (i in seq_along(conjuntos)) {
        valor <- as.character(conjuntos[[i]][[variable]])
        valor[!is.na(valor) & !nzchar(trimws(valor))] <- NA_character_
        valor[is.na(valor)] <- "Dato no informado"
        if (i == 1L) conjuntos[[i]][[variable]] <- factor(valor) else conjuntos[[i]][[variable]] <- valor
      }
    } else {
      valor_entrena <- suppressWarnings(as.numeric(conjuntos[[1]][[variable]]))
      valor_entrena[!is.finite(valor_entrena)] <- NA_real_
      mediana <- stats::median(valor_entrena, na.rm = TRUE)
      if (!is.finite(mediana)) mediana <- 0
      medianas[[variable]] <- mediana
      for (i in seq_along(conjuntos)) {
        valor <- suppressWarnings(as.numeric(conjuntos[[i]][[variable]]))
        valor[!is.finite(valor)] <- mediana
        conjuntos[[i]][[variable]] <- valor
      }
    }
  }
  list(entrenamiento = conjuntos[[1]], validacion = conjuntos[[2]], prueba = conjuntos[[3]],
       medianas = medianas, categoricas = categoricas)
}

texto_formula <- function(modelo_o_formula) {
  f <- if (inherits(modelo_o_formula, "lm")) formula(modelo_o_formula) else modelo_o_formula
  paste(deparse(f, width.cutoff = 500L), collapse = " ")
}

predecir_niveles_conocidos <- function(modelo, datos) {
  pred <- rep(NA_real_, nrow(datos))
  validos <- rep(TRUE, nrow(datos))
  nuevos <- datos
  if (length(modelo$xlevels)) {
    for (variable in names(modelo$xlevels)) {
      if (!variable %in% names(nuevos)) {
        validos[] <- FALSE
        next
      }
      valor <- as.character(nuevos[[variable]])
      niveles <- modelo$xlevels[[variable]]
      validos <- validos & !is.na(valor) & valor %in% niveles
      nuevos[[variable]] <- factor(valor, levels = niveles)
    }
  }
  if (any(validos)) {
    pred[validos] <- tryCatch(as.numeric(predict(modelo, newdata = nuevos[validos, , drop = FALSE])),
                              error = function(e) rep(NA_real_, sum(validos)))
  }
  list(prediccion = pred, filas_estimables = sum(is.finite(pred)), cobertura_pct = if (nrow(datos)) 100 * mean(is.finite(pred)) else 0)
}

evaluar_modelo_holdout <- function(modelo, datos, etapa, filas_comunes = NULL) {
  pred <- predecir_niveles_conocidos(modelo, datos)$prediccion
  validos <- is.finite(pred) & is.finite(datos$consumo_pct_requerimiento)
  if (!is.null(filas_comunes)) validos <- validos & filas_comunes
  if (!any(validos)) return(data.frame(Etapa = etapa, RMSE = Inf, MAE = Inf, N = 0, Cobertura_pct = 0))
  error <- datos$consumo_pct_requerimiento[validos] - pred[validos]
  data.frame(Etapa = etapa, RMSE = sqrt(mean(error^2)), MAE = mean(abs(error)), N = sum(validos),
             Cobertura_pct = 100 * sum(validos) / nrow(datos))
}

diagnosticar_supuestos <- function(modelo, datos_desarrollo) {
  p_texto <- function(p) if (!is.finite(p)) "No calculable" else if (p < .001) "p < 0,001" else paste0("p = ", formato_numero(p, 4))
  interpretar <- function(p, texto_rechazo, texto_no_rechazo) {
    if (!is.finite(p)) return("No fue posible interpretar la prueba con estos datos.")
    if (p < 0.05) paste0("Se rechaza H₀: ", texto_rechazo)
    else paste0("No se rechaza H₀: ", texto_no_rechazo, "; esto no demuestra que H₀ sea cierta.")
  }
  filas <- list()

  # RESET: revisa si potencias de los valores ajustados sugieren una forma no lineal.
  reset <- tryCatch({
    datos_aux <- modelo$model
    ajustados <- fitted(modelo)
    datos_aux$.ajustado2 <- ajustados^2
    datos_aux$.ajustado3 <- ajustados^3
    formula_base <- formula(modelo)
    modelo_base_aux <- lm(formula_base, data = datos_aux)
    modelo_reset <- lm(update(formula_base, . ~ . + .ajustado2 + .ajustado3), data = datos_aux)
    tabla <- anova(modelo_base_aux, modelo_reset)
    c(F = as.numeric(tabla$F[2]), p = as.numeric(tabla$`Pr(>F)`[2]))
  }, error = function(e) c(F = NA_real_, p = NA_real_))
  reset_p <- unname(reset["p"])
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Forma funcional (RESET; F parcial)",
    `Hipótesis nula / referencia` = "H₀: los términos adicionales de RESET no mejoran el modelo.",
    Resultado = paste0("F = ", formato_numero(reset["F"], 2), "; ", p_texto(reset_p)),
    Interpretación = interpretar(reset_p, "los términos añadidos aportan evidencia de una forma funcional incompleta; revisar no linealidad.", "esta prueba no detecta evidencia suficiente de términos omitidos."),
    check.names = FALSE
  )

  # Breusch–Pagan: contrasta si la varianza residual cambia con los predictores.
  bp <- tryCatch({
    X <- model.matrix(modelo)
    e2 <- residuals(modelo)^2
    ajuste_aux <- lm.fit(X, e2)
    tss <- sum((e2 - mean(e2))^2)
    rango <- max(1L, qr(X)$rank - 1L)
    r2 <- if (tss > 0) max(0, min(1, 1 - sum(ajuste_aux$residuals^2) / tss)) else NA_real_
    estadistico <- length(e2) * r2
    c(estadistico = estadistico, p = pchisq(estadistico, df = rango, lower.tail = FALSE))
  }, error = function(e) c(estadistico = NA_real_, p = NA_real_))
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Varianza constante (Breusch–Pagan)",
    `Hipótesis nula / referencia` = "H₀: la varianza de los errores es constante.",
    Resultado = if (is.finite(bp["estadistico"])) paste0("LM = ", formato_numero(bp["estadistico"], 2), "; ", p_texto(bp["p"])) else "No calculable",
    Interpretación = interpretar(bp["p"], "hay evidencia de varianza no constante; los errores estándar usuales pueden ser poco fiables.", "no se detecta evidencia suficiente contra la varianza constante."),
    check.names = FALSE
  )

  # Shapiro–Wilk se calcula con una muestra reproducible de hasta 5.000 residuos.
  normalidad_p <- tryCatch({
    residuos <- residuals(modelo)
    if (length(residuos) > 5000) {
      posiciones <- unique(round(seq(1, length(residuos), length.out = 5000)))
      residuos <- residuos[posiciones]
    }
    shapiro.test(residuos)$p.value
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Normalidad de residuos (Shapiro–Wilk)",
    `Hipótesis nula / referencia` = "H₀: los residuos siguen una distribución normal.",
    Resultado = p_texto(normalidad_p),
    Interpretación = interpretar(normalidad_p, "los residuos se apartan de la normalidad; revisar el gráfico Q–Q y considerar su efecto en la inferencia.", "no se detecta evidencia suficiente contra la normalidad; complementar con el gráfico Q–Q."),
    check.names = FALSE
  )

  # Correlación residual de orden 1 dentro de cada serie proyecto-material-actividad.
  autocor <- tryCatch({
    n <- min(nrow(datos_desarrollo), length(residuals(modelo)))
    d <- datos_desarrollo[seq_len(n), , drop = FALSE]
    d$.residuo <- residuals(modelo)[seq_len(n)]
    columnas_grupo <- intersect(c("proyecto_id", "material_id", "unidad_material", "actividad_id"), names(d))
    if (!length(columnas_grupo) || !"periodo" %in% names(d)) {
      NA_real_
    } else {
    grupo <- do.call(interaction, c(lapply(d[columnas_grupo], as.factor), list(drop = TRUE, lex.order = TRUE)))
      valores <- lapply(split(d, grupo), function(z) {
        z <- z[order(z$periodo), , drop = FALSE]
        if (nrow(z) < 3) return(NA_real_)
        suppressWarnings(cor(z$.residuo[-nrow(z)], z$.residuo[-1], use = "complete.obs"))
      })
      valores <- unlist(valores)
      valores <- valores[is.finite(valores)]
      if (length(valores)) median(abs(valores)) else NA_real_
    }
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Independencia temporal (correlación residual lag 1)",
    `Hipótesis nula / referencia` = "No se aplica una prueba formal; se resume la correlación entre semanas consecutivas.",
    Resultado = if (is.finite(autocor)) paste0("Mediana de |r| = ", formato_numero(autocor, 3)) else "No calculable en las series seleccionadas",
    Interpretación = if (is.finite(autocor) && autocor > 0.20) "La correlación supera el umbral descriptivo; revisar dependencia entre semanas. No es una decisión basada en un valor p." else "La correlación no supera el umbral descriptivo; esto no demuestra independencia temporal.",
    check.names = FALSE
  )

  # VIF se informa para predictores cuantitativos; los factores se revisan como bloques.
  vif <- tryCatch({
    terminos <- attr(terms(modelo), "term.labels")
    numericas <- terminos[vapply(terminos, function(v) v %in% names(modelo$model) && is.numeric(modelo$model[[v]]), logical(1))]
    if (length(numericas) < 2) {
      NA_real_
    } else {
      X <- as.matrix(modelo$model[numericas])
      valores <- vapply(seq_len(ncol(X)), function(j) {
        aux <- lm.fit(cbind(1, X[, -j, drop = FALSE]), X[, j])
        tss <- sum((X[, j] - mean(X[, j]))^2)
        r2 <- if (tss > 0) max(0, min(1, 1 - sum(aux$residuals^2) / tss)) else 1
        if (r2 >= 1) Inf else 1 / (1 - r2)
      }, numeric(1))
      max(valores, na.rm = TRUE)
    }
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Colinealidad (VIF, predictores cuantitativos)",
    `Hipótesis nula / referencia` = "No es una prueba de hipótesis; VIF > 5 es una señal orientativa de redundancia.",
    Resultado = if (is.infinite(vif)) "Máximo VIF = infinito" else if (is.finite(vif)) paste0("Máximo VIF = ", formato_numero(vif, 2)) else "No calculable con menos de dos predictores cuantitativos",
    Interpretación = if (is.infinite(vif) || (is.finite(vif) && vif > 5)) "El VIF supera la referencia; los coeficientes pueden ser inestables y difíciles de separar." else "El VIF no supera la referencia usada; no descarta toda colinealidad.",
    check.names = FALSE
  )

  # Cook se muestra como diagnóstico complementario; no implica eliminación automática.
  influencia <- tryCatch(sum(cooks.distance(modelo) > 4 / nobs(modelo), na.rm = TRUE),
                         error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Observaciones influyentes (Cook)",
    `Hipótesis nula / referencia` = "No es una prueba de hipótesis; 4/n es una regla de cribado.",
    Resultado = if (is.finite(influencia)) paste0(influencia, " sobre umbral 4/n") else "No calculable",
    Interpretación = if (is.finite(influencia) && influencia > 0) "Hay observaciones que superan 4/n; inspeccionar su origen e influencia, sin eliminarlas automáticamente." else "No se detectaron observaciones sobre 4/n; la regla no prueba que todas tengan igual influencia.",
    check.names = FALSE
  )
  do.call(rbind, filas)
}

ajustar_regresion <- function(base, metodo_seleccion = "Forward") {
  metodos <- c("Forward", "Backward", "Stepwise")
  if (length(metodo_seleccion) != 1L || !metodo_seleccion %in% metodos) {
    return(list(ok = FALSE, mensaje = "Seleccione Forward, Backward o Stepwise."))
  }
  candidatas_disponibles <- intersect(names(etiquetas_predictoras), names(base))
  faltantes <- setdiff(c("consumo_pct_requerimiento", "periodo"), names(base))
  if (length(faltantes)) return(list(ok = FALSE, mensaje = paste("Faltan columnas para el modelo:", paste(faltantes, collapse = ", "))))
  base$periodo <- as.Date(base$periodo)
  base <- base[complete.cases(base[c("consumo_pct_requerimiento", "periodo")]) & is.finite(base$consumo_pct_requerimiento) & base$consumo_pct_requerimiento >= 0, , drop = FALSE]
  if (nrow(base) < 120 || length(unique(base$actividad_id)) < 5 || !is.finite(sd(base$consumo_pct_requerimiento)) || sd(base$consumo_pct_requerimiento) == 0) {
    return(list(ok = FALSE, mensaje = paste0("La selección contiene ", nrow(base), " observaciones completas y ", length(unique(base$actividad_id)), " actividades. Se requieren al menos 120 observaciones, 5 actividades y variación en el consumo.")))
  }
  if (!length(candidatas_disponibles)) return(list(ok = FALSE, mensaje = "No hay variables candidatas disponibles para la selección."))
  fechas <- sort(unique(base$periodo))
  if (length(fechas) < 10) return(list(ok = FALSE, mensaje = "Se necesitan al menos 10 períodos distintos para validación temporal."))
  corte_entrena <- fechas[max(1, floor(length(fechas) * .70))]
  corte_valida <- fechas[max(2, floor(length(fechas) * .85))]
  entrenamiento_original <- base[base$periodo <= corte_entrena, , drop = FALSE]
  validacion_original <- base[base$periodo > corte_entrena & base$periodo <= corte_valida, , drop = FALSE]
  prueba_original <- base[base$periodo > corte_valida, , drop = FALSE]
  if (nrow(entrenamiento_original) < 60 || nrow(validacion_original) < 20 || nrow(prueba_original) < 20) {
    return(list(ok = FALSE, mensaje = "La selección no permite formar conjuntos temporales suficientes de entrenamiento, validación y prueba."))
  }
  tabla_eda <- evaluar_predictoras_eda(entrenamiento_original)
  candidatas <- intersect(candidatas_disponibles, tabla_eda$variable_id[tabla_eda[["Candidata para selección"]] == "Sí"])
  if (!length(candidatas)) return(list(ok = FALSE, mensaje = "Ninguna variable superó el control mínimo de datos y variación del EDA."))
  preparados <- preparar_predictoras_modelo(entrenamiento_original, validacion_original, prueba_original, candidatas)
  entrenamiento <- preparados$entrenamiento
  validacion <- preparados$validacion
  prueba <- preparados$prueba
  formula_nula <- reformulate(character(), response = "consumo_pct_requerimiento")
  formula_completa <- reformulate(candidatas, response = "consumo_pct_requerimiento")
  scope <- list(lower = formula_nula, upper = formula_completa)
  direccion <- switch(metodo_seleccion, Forward = "forward", Backward = "backward", Stepwise = "both")
  modelo_seleccion <- tryCatch({
    modelo_inicio <- if (metodo_seleccion == "Backward") lm(formula_completa, data = entrenamiento) else lm(formula_nula, data = entrenamiento)
    suppressWarnings(stats::step(modelo_inicio, scope = scope, direction = direccion, k = 2, trace = 0))
  }, error = function(e) e)
  if (inherits(modelo_seleccion, "error")) return(list(ok = FALSE, mensaje = paste0("La selección ", metodo_seleccion, " con AIC no pudo completarse: ", conditionMessage(modelo_seleccion))))
  formula_modelo <- formula(modelo_seleccion)
  predictores_finales <- attr(terms(modelo_seleccion), "term.labels")
  pred_validacion <- predecir_niveles_conocidos(modelo_seleccion, validacion)$prediccion
  validos_validacion <- is.finite(pred_validacion) & is.finite(validacion$consumo_pct_requerimiento)
  if (sum(validos_validacion) < 20) return(list(ok = FALSE, mensaje = "El modelo seleccionado permite evaluar menos de 20 observaciones en validación."))
  error_validacion <- validacion$consumo_pct_requerimiento[validos_validacion] - pred_validacion[validos_validacion]
  desarrollo <- entrenamiento
  validacion_desarrollo <- validacion
  for (variable in preparados$categoricas) {
    desarrollo[[variable]] <- as.character(desarrollo[[variable]])
    validacion_desarrollo[[variable]] <- as.character(validacion_desarrollo[[variable]])
  }
  desarrollo <- rbind(desarrollo, validacion_desarrollo)
  for (variable in preparados$categoricas) desarrollo[[variable]] <- factor(desarrollo[[variable]])
  modelo <- lm(formula_modelo, data = desarrollo)
  pred <- predecir_niveles_conocidos(modelo, prueba)$prediccion
  validos <- is.finite(pred) & is.finite(prueba$consumo_pct_requerimiento)
  if (sum(validos) < 20) return(list(ok = FALSE, mensaje = "El modelo seleccionado permite evaluar menos de 20 observaciones en la prueba temporal."))
  error <- prueba$consumo_pct_requerimiento[validos] - pred[validos]
  resumen <- summary(modelo)
  coeficientes <- as.data.frame(resumen$coefficients)
  coeficientes$termino <- rownames(coeficientes)
  rownames(coeficientes) <- NULL
  names(coeficientes)[1:4] <- c("estimacion", "error_estandar", "estadistico_t", "valor_p")
  seleccion <- tabla_eda
  seleccion$`N válido en entrenamiento` <- seleccion$N_valido
  seleccion$`Faltantes en entrenamiento (%)` <- seleccion$Faltantes_pct
  seleccion$`Elegible para selección` <- ifelse(seleccion$variable_id %in% candidatas, "Sí", "No")
  seleccion$`Seleccionada en el modelo final` <- ifelse(seleccion$variable_id %in% predictores_finales, "Sí", "No")
  seleccion$Motivo <- ifelse(!seleccion$variable_id %in% candidatas,
    "No cumplió el control mínimo del EDA (datos válidos y variación)",
    ifelse(seleccion$variable_id %in% predictores_finales,
      paste0("Retenida por ", metodo_seleccion, " según AIC"),
      paste0("No retenida por ", metodo_seleccion, " según AIC")))
  seleccion$variable_id <- NULL
  comparacion <- data.frame(
    Metodo = paste0("Regresión lineal múltiple · selección ", metodo_seleccion, " con AIC"),
    Formula = texto_formula(formula_modelo), R2 = resumen$r.squared,
    R2_ajustado = resumen$adj.r.squared, AIC = AIC(modelo), BIC = BIC(modelo),
    RMSE = sqrt(mean(error_validacion^2)), MAE = mean(abs(error_validacion)),
    N = sum(validos_validacion), Cobertura_pct = 100 * mean(validos_validacion), stringsAsFactors = FALSE
  )
  list(
    ok = TRUE, modelo = modelo, entrenamiento = entrenamiento, validacion = validacion,
    prueba = prueba[validos, ], prediccion = pred[validos], coeficientes = coeficientes,
    evaluacion_eda = tabla_eda, seleccion = seleccion, comparacion_modelos = comparacion,
    diagnosticos_supuestos = diagnosticar_supuestos(modelo, desarrollo),
    metodo_final = paste0("Regresión lineal múltiple con selección ", metodo_seleccion, " y criterio AIC"),
    metricas = data.frame(Metrica = c("R² ajustado (desarrollo)", "RMSE (prueba temporal)", "MAE (prueba temporal)", "Observaciones de prueba", "Cobertura de prueba (%)"),
      Valor = c(resumen$adj.r.squared, sqrt(mean(error^2)), mean(abs(error)), sum(validos), 100 * mean(validos))),
    formula = texto_formula(formula_modelo), corte_entrena = corte_entrena, corte_valida = corte_valida,
    metodo_seleccion = metodo_seleccion, variables_candidatas = candidatas
  )
}

prueba_material <- function(tabla) {
  completa <- tabla[complete.cases(tabla[c("presupuesto", "compra", "consumo_estimado")]), , drop = FALSE]
  if (nrow(completa) < 3) return(list(ok = FALSE, mensaje = "Se requieren al menos tres proyectos comparables para aplicar la prueba relacionada."))
  matriz <- as.matrix(completa[c("presupuesto", "compra", "consumo_estimado")])
  if (!all(apply(matriz, 2, function(x) length(unique(x)) > 1))) {
    return(list(ok = FALSE, mensaje = "Una de las cantidades no varía entre proyectos; se muestra solo la comparación descriptiva."))
  }
  friedman <- tryCatch(friedman.test(matriz), error = function(e) NULL)
  pares <- list(c("Presupuesto", "Compra", 1, 2), c("Presupuesto", "Consumo estimado", 1, 3),
                c("Compra", "Consumo estimado", 2, 3))
  p <- vapply(pares, function(par) tryCatch(wilcox.test(matriz[, as.numeric(par[3])], matriz[, as.numeric(par[4])],
    paired = TRUE, exact = FALSE)$p.value, error = function(e) NA_real_), numeric(1))
  comparaciones <- data.frame(
    Comparacion = vapply(pares, function(x) paste(x[1], "vs.", x[2]), character(1)),
    `p sin ajustar` = p,
    `p ajustado (Holm)` = p.adjust(p, method = "holm"), check.names = FALSE)
  list(ok = !is.null(friedman), n = nrow(completa), friedman = friedman,
       comparaciones = comparaciones,
       mensaje = if (is.null(friedman)) "No fue posible calcular la prueba de Friedman." else "Prueba calculada correctamente.")
}

diccionario_real_dashboard <- function() {
  presto <- data.frame(
    base_id = "presto", Base = "Presto consolidado",
    variable_id = c("Tipo","Familia","Capitulo","Capitulos","Agrupacion","Cod. Partida","Partida","Codigo","Descripcion","Cantidad","Unidad","Precio Unit. ($)","Importe ($)","N Viv. (Factor)","Cantidad Total","Importe Total ($)","archivo_origen","subcarpeta"),
    Tipo = c(rep("Categórica",5),"Identificador","Texto","Identificador","Texto","Numérica","Categórica","Monetaria","Monetaria","Numérica","Numérica","Monetaria","Texto","Texto"),
    Unidad = c(rep("No aplica",9),"Unidad del recurso","No aplica","CLP por unidad","CLP","Viviendas por unidad presupuestaria","Unidad del recurso","CLP","No aplica","No aplica"),
    Definicion = c(
      "Tipo de fila presupuestaria; permite distinguir materiales de otros recursos.","Familia presupuestaria del recurso.","Código o nivel principal del capítulo de obra.","Nombre o descripción del capítulo y subcapítulo.","Agrupación o tipología informada en la fuente.","Código de partida de obra.","Nombre de la partida de obra.","Código empresarial del recurso o material.","Descripción empresarial del recurso.","Cantidad presupuestada en la fila original.","Unidad de medida informada por Presto.","Precio unitario presupuestario de referencia.","Importe presupuestario de la fila.","Factor interno de viviendas: un pareo completo cuenta como una unidad y cada departamento como una vivienda.","Cantidad escalada mediante el factor interno cuando corresponde.","Importe total presupuestario después del escalamiento.","Nombre del archivo empresarial de procedencia.","Carpeta original usada para conservar trazabilidad y clasificación."),
    Tratamiento = c("Se conserva y se usa para filtrar filas Material.",rep("Se conserva desde la fuente empresarial.",12),"Se completa mediante el criterio interno documentado; no es una variable simulada.","Se deriva de cantidad y factor cuando el archivo permite hacerlo.","Se deriva del importe y el factor cuando corresponde.","Se agrega durante la consolidación.","Se agrega durante la consolidación."),
    Oportunidad = c(
      "Usar un catálogo común de tipos para facilitar los filtros y las comparaciones.",
      "Homologar las familias presupuestarias entre proyectos.",
      "Unificar los códigos de capítulo utilizados en las obras.",
      "Normalizar los nombres de capítulos y subcapítulos.",
      "Acordar un catálogo compartido para las agrupaciones presupuestarias.",
      "Validar equivalencias de códigos de partida entre proyectos.",
      "Mantener un catálogo de nombres de partidas asociado a sus códigos.",
      "Construir una tabla de equivalencias para los códigos empresariales de materiales.",
      "Estandarizar descripciones para reconocer recursos equivalentes.",
      "Definir unidades de referencia comparables por recurso.",
      "Completar y homologar unidades para mejorar la cobertura de los análisis.",
      "Vincular el precio presupuestario con el precio de compra registrado.",
      "Relacionar el importe presupuestario con las órdenes efectivamente emitidas.",
      "Mantener documentado el criterio interno y sus factores para reproducir el cálculo.",
      "Dejar visible el cálculo aplicado al total de cantidades.",
      "Contrastar los importes presupuestados con el gasto ejecutado cuando se disponga de esa información.",
      "Aprovechar el archivo de origen para reforzar la trazabilidad.",
      "Relacionar la carpeta de procedencia con el catálogo oficial de proyectos."),
    stringsAsFactors = FALSE
  )
  batalla <- data.frame(
    base_id = "batalla", Base = "Sábana de materiales consolidada",
    variable_id = c("Recurso","Descripción","Unidad","Cantidad","Validación","Observación","archivo_origen","subcarpeta","hoja_origen"),
    Tipo = c("Identificador","Texto","Categórica","Numérica","Texto","Texto","Texto","Texto","Texto"),
    Unidad = c("No aplica","No aplica","No aplica","Unidad del recurso",rep("No aplica",5)),
    Definicion = c("Código del recurso o material.","Descripción del recurso.","Unidad de medida informada.","Cantidad informada en la sábana.","Campo reservado para el resultado de validación.","Campo reservado para observaciones de revisión.","Archivo empresarial de procedencia.","Carpeta original de procedencia.","Hoja de Excel de procedencia."),
    Tratamiento = c(rep("Se conserva desde la fuente empresarial.",6),rep("Se agrega durante la consolidación para asegurar trazabilidad.",3)),
    Oportunidad = c("Vincular los recursos con el código Presto mediante una tabla de equivalencias.",
      "Estandarizar las descripciones de materiales.",
      "Completar unidades compatibles para comparar cantidades.",
      "Relacionar las cantidades informadas con las órdenes y recepciones correspondientes.",
      "Aprovechar el campo para registrar resultados de validación.",
      "Usar el campo para documentar decisiones de revisión.",
      "Conservar el archivo de origen para trazabilidad.",
      "Vincular la subcarpeta con el catálogo de proyectos.",
      "Conservar la hoja de origen para facilitar la revisión."),
    stringsAsFactors = FALSE
  )
  rbind(presto, batalla)
}

fichas_simulacion_dashboard <- function() {
  data.frame(
    Base = c("Referencia presupuestaria Presto","Programación de obra","Avance de obra","Órdenes de compra","Recepciones","Movimientos de bodega","Consumo analítico"),
    Origen = c("Empresarial procesado con vínculo simulado","Simulado desde estructura Presto","Simulado por escenario","Simulado con ancla Presto","Simulado desde órdenes","Simulado por eventos conciliados","Derivado de las bases anteriores"),
    `Por qué se incorporó` = c(
      "Aporta los códigos, unidades, cantidades, precios e importes de referencia.","Representa la estructura temporal tipo carta Gantt descrita en las reuniones con la constructora.","Permite estudiar la relación entre avance y consumo.","Permite comparar presupuesto y compra y medir abastecimiento.","Distingue la compra de la recepción y permite calcular plazo de entrega y entregas parciales.","Permite reconstruir entradas, salidas, saldo y consumo estimado.","Unifica presupuesto, compra y salida trazable por material, actividad y período."),
    `Ancla empresarial` = c("Filas Material de Presto; se conservan cantidad, precio, importe, código y unidad.","Capítulo y subcapítulo Presto; peso por importe presupuestario.","Actividad y fechas de la programación simulada.","Cantidad y precio presupuestarios Presto; proyecto, actividad, material y unidad.","Orden simulada, cantidad ordenada y fechas de compromiso.","Recepciones, requerimiento presupuestario y proyecto/material.","Presupuesto Presto, órdenes, salidas elegibles y fechas comunes."),
    `Regla o distribución efectivamente utilizada` = c(
      "Agregación determinista por proyecto–actividad–material–unidad, conservando todos los materiales con código, unidad y cantidad válida.","Duración determinista: 10 + 30×raíz(importe actividad / importe máximo). Actividades secuenciales en días hábiles; inicio del portafolio 06-01-2025.","Retraso semanal = máximo(0, Normal(media del escenario, DE del escenario)); cortes semanales; avance planificado y observado lineales según tiempo transcurrido.","Plazo de entrega y retraso de recepción: uniforme discreta en los rangos del escenario. Precio unitario: copia del precio de referencia Presto, sin variación aleatoria. Cantidad: factor fijo del escenario×cantidad Presto. Proveedor: asignación determinista anónima.","Entrega parcial: Bernoulli con probabilidad del escenario. Si ocurre, se divide 60%/40%; si no, 100%. La fecha deriva de compromiso más retraso.","Stock inicial = proporción del escenario×requerimiento. Consumo total = factor del escenario×requerimiento. Distribución semanal mediante pesos seno; vínculo a actividad mediante Bernoulli de cobertura.","Agregación determinista por proyecto–material–actividad–período. El consumo estimado incluye solo salidas vinculadas; la cobertura es salida elegible / salida total."),
    `Parámetros numéricos` = c(
      "Sin límite de materiales por actividad.","Duración entre 10 y 40 días hábiles; desfase de inicio de 14 días entre proyectos.","Favorable N(0;0,5), base N(1;1), adverso N(3;1,5) semanas, truncadas en cero.","Plazo de entrega: 3–7, 5–14 y 10–28 días. Factor cantidad: 1,00; 1,05; 1,10. Precio de compra: referencia Presto, sin variación.","Probabilidad parcial: 0,10; 0,25; 0,45. Retraso: −1–2; 0–5; 2–14 días.","Stock inicial: 0,10; 0,08; 0,05. Consumo total: 0,95; 0,95; 0,90. Cobertura: 0,95; 0,85; 0,70.","No agrega parámetros aleatorios propios; hereda los anteriores."),
    `Respaldo de la estructura` = c(
      "Archivos Presto de la empresa; Data Brief.","Carta Gantt mencionada por la empresa; Limbong et al.; Widhiawati et al.","Data Brief; información de avance prometida; Konior y Szóstak.","Órdenes prometidas por la empresa; Kar y Jha; Güths et al.","Órdenes y movimientos prometidos; Kar y Jha; Ren et al.","Movimientos prometidos; Ren et al.; Castillo Rodríguez et al.","Data Brief; Limbong et al.; Widhiawati et al.; Ren et al."),
    Oportunidad = c(
      "Enlazar capítulos y subcapítulos con los códigos operacionales de actividad.",
      "Contrastar la secuencia de actividades con la Carta Gantt de cada obra.",
      "Calibrar el avance con las mediciones periódicas de obra.",
      "Reemplazar los factores de sensibilidad por fechas y condiciones registradas.",
      "Ajustar la parcialidad y los plazos a los registros de recepción.",
      "Validar el vínculo entre las salidas de bodega y el uso de materiales en obra.",
      "Contrastar el consumo estimado con registros observados de utilización."),
    stringsAsFactors = FALSE, check.names = FALSE
  )
}

parametros_escenario_dashboard <- function() {
  data.frame(
    `Parámetro` = c("Retraso de avance: media (semanas)","Retraso de avance: DE (semanas)","Plazo de entrega (días)","Retraso de recepción (días)","Probabilidad de entrega parcial","Factor de cantidad comprada","Factor de consumo total","Cobertura de consumo estimado","Proporción de stock inicial"),
    Favorable = c("0,0","0,5","3–7","−1–2","0,10","1,00","0,95","0,95","0,10"),
    Base = c("1,0","1,0","5–14","0–5","0,25","1,05","0,95","0,85","0,08"),
    Adverso = c("3,0","1,5","10–28","2–14","0,45","1,10","0,90","0,70","0,05"),
    Criterio = "Valor de sensibilidad definido para construir y comparar los tres escenarios.",
    check.names = FALSE
  )
}

# -----------------------------------------------------------------------------
# Pestaña 1: contexto y procedencia
# -----------------------------------------------------------------------------
antecedente_propuesta_ui <- function(numero, area, titulo, que_hicieron, donde_datos,
                                     metodo, resultados, aporte, referencia, url) {
  tags$details(
    class = "proposal-evidence-card",
    tags$summary(
      span(class = "proposal-evidence-number", numero),
      span(class = "proposal-evidence-heading",
           span(class = "proposal-evidence-area", area),
           strong(titulo)),
      span(class = "proposal-evidence-toggle", "Ver estudio")
    ),
    div(
      class = "proposal-evidence-body",
      div(class = "proposal-evidence-field", strong("¿Qué hicieron?"), p(que_hicieron)),
      div(class = "proposal-evidence-field", strong("¿Dónde y con qué datos?"), p(donde_datos)),
      div(class = "proposal-evidence-field", strong("¿Cómo lo hicieron?"), p(metodo)),
      div(class = "proposal-evidence-field", strong("¿Qué resultados obtuvieron?"), p(resultados)),
      div(class = "proposal-evidence-field proposal-evidence-contribution",
          strong("¿Cómo orienta este proyecto?"), p(aporte)),
      tags$a(class = "proposal-evidence-link", href = url, target = "_blank",
             rel = "noopener noreferrer", referencia)
    )
  )
}

contexto_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(
      class = "proposal-hero",
      span(class = "proposal-kicker", "Proyecto 03 · Problema general"),
      h2("De la orden de compra macro a la compra por avance de obra"),
      p("La propuesta busca mejorar la planificación del abastecimiento y reducir la exposición a faltantes y compras anticipadas. Su alcance completo requiere integrar decisiones estadísticas, operacionales y tecnológicas."),
      div(class = "proposal-decision",
          strong("Decisión que se desea apoyar"),
          span("¿Qué materiales conviene seguir comprando de forma macro y cuáles deberían abastecerse según el avance físico de la obra?"))
    ),
    div(class = "section-intro proposal-literature-intro",
        h2("¿Cómo se ha abordado este problema desde otras áreas?"),
        p("Cada estudio resuelve una parte de la problemática. Abre los bloques para conocer su contexto, datos, método, resultados y aporte a esta consultoría.")),
    div(
      class = "proposal-evidence-grid",
      antecedente_propuesta_ui(
        "01", "Logística de materiales", "Vincular entregas, actividades y costos",
        "Fang y Ng construyeron un modelo para organizar la logística de materiales y relacionar el programa de obra con las entregas.",
        "Analizaron la logística de una obra residencial de Hong Kong con uso intensivo de elementos prefabricados. Luego ilustraron el modelo con ocho actividades y sus consumos diarios de recursos.",
        "Asignaron costos a las actividades logísticas y aplicaron un algoritmo genético para elegir inicios de actividades y frecuencia de entregas, buscando reducir el costo logístico.",
        "En el ejemplo numérico, el costo mínimo fue de US$21.730 y el plan consideró entregas hasta el día 41. Es un resultado del caso ilustrativo, no una estimación para esta constructora.",
        "Muestra cómo conectar programación de obra, cantidades y entregas. No estudia la asociación estadística entre avance físico y consumo observado.",
        "Fang y Ng (2008) · texto completo en PDF",
        "https://www.irbnet.de/daten/iconda/CIB14635.pdf"
      ),
      antecedente_propuesta_ui(
        "02", "BIM y planificación digital", "Vincular materiales y actividades",
        "Kalantari, Taghaddos y Heydari desarrollaron un marco BIM para automatizar parcialmente la planificación de compras de materiales.",
        "Lo implementaron en un proyecto de construcción industrial. Extrajeron del modelo BIM cantidades, especificaciones y costos, e incorporaron restricciones financieras, almacenamiento, inflación y modalidades de pago.",
        "Conectaron información IFC con un motor de optimización y una representación BIM 4D para relacionar materiales, actividades y tiempo.",
        "El marco generó conjuntamente un programa de trabajo y un plan de órdenes de materiales bajo restricciones operacionales y financieras.",
        "Muestra cómo una programación detallada puede conectarse con requerimientos de materiales. Su aplicación exige información BIM estructurada que no forma parte de las bases actuales del proyecto.",
        "Kalantari, Taghaddos y Heydari (2024)",
        "https://doi.org/10.1016/j.autcon.2024.105803"
      ),
      antecedente_propuesta_ui(
        "03", "Estadística y pronóstico", "Anticipar necesidades de materiales",
        "Enríquez Zárate y Rodríguez Lozada compararon métodos de pronóstico para apoyar decisiones de compra e inventario.",
        "Trabajaron en una comercializadora de materiales de construcción de Tlaxcala, México. El análisis utilizó ventas históricas de cemento gris y 52 observaciones semanales para entrenar los modelos.",
        "Compararon regresión lineal y no lineal, suavización exponencial, redes neuronales, Box-Jenkins y prácticas simples utilizadas en el entorno empresarial.",
        "La regresión logarítmica presentó el mejor comportamiento y acertó en 88% de las ocasiones la dirección de la demanda.",
        "Respalda el uso de modelos estadísticos para anticipar necesidades y apoyar compras. Estudia ventas de una comercializadora, no consumo vinculado al avance físico de una obra.",
        "Enríquez Zárate y Rodríguez Lozada (2021)",
        "https://www.redalyc.org/journal/6379/637968303002/637968303002.pdf"
      )
    ),
    div(
      class = "literature-bridge",
      div(class = "literature-bridge-icon", "→"),
      div(
        strong("Del problema general al alcance estadístico"),
        p("La logística integra actividades, costos y entregas; BIM conecta materiales con actividades y la estadística permite estudiar o anticipar necesidades. Cada enfoque aborda una parte de la Propuesta 3. Esta presentación se concentra en las dos preguntas definidas en el Data Brief.")
      )
    ),
    div(class = "research-question-heading",
        span("Preguntas que guían esta presentación"),
        p("El EDA, las comparaciones y el modelo se organizan exclusivamente en torno a estas preguntas.")),
    div(class="brief-questions research-questions",
      div(class="brief-question brief-primary",
          span(class="question-label", "Pregunta estadística principal"),
          p("¿Qué variables disponibles presentan asociación con el consumo observado de materiales en los proyectos analizados?"),
          tags$small("El EDA se realiza antes de seleccionar las variables que ingresarán al modelo de consumo.")),
      div(class="brief-question brief-secondary",
          span(class="question-label", "Pregunta complementaria"),
          p("¿Existen diferencias estadísticamente significativas entre las cantidades presupuestadas, compradas y observadas de los materiales?"),
          tags$small("Orienta la comparación entre planificación, adquisición y utilización."))),
    div(class = "scope-note",
        strong("Alcance de la entrega"),
        p("El trabajo presenta una aproximación estadística y metodológica. No implementa una solución integral de abastecimiento ni reemplaza la evaluación conjunta de planificación, adquisiciones, bodega, administración e informática.")),
    h3("Procedencia de la información"),
    div(class = "origin-definitions",
      div(class = "origin-definition origin-definition-real", span(class="origin-chip origin-real","Dato empresarial"), p("Información recibida o confirmada por la empresa; puede estar ordenada o integrada, pero no fue inventada.")),
      div(class = "origin-definition origin-definition-simulated", span(class="origin-chip origin-simulado","Dato simulado"), p("Información generada con reglas declaradas para demostrar el flujo estadístico y la trazabilidad.")),
      div(class = "origin-definition origin-definition-derived", span(class="origin-chip origin-derivado","Dato derivado"), p("Resultado calculado desde otras variables, como una razón, suma, promedio o indicador de cobertura."))),
    uiOutput(ns("resumen_fuentes")),
    div(class = "table-card", h3("Calidad de las bases empresariales disponibles"),
        p(class = "chart-note", "La tabla resume la calidad de los archivos recibidos. El detalle siguiente muestra los ajustes aplicados solo a una copia de análisis; los archivos fuente permanecen intactos."),
        tableOutput(ns("calidad_real")),
        h4("Tratamiento de valores faltantes"), tableOutput(ns("imputacion_real"))),
    tags$details(class="quality-details",tags$summary("Ver parámetros completos de los tres escenarios"),
      div(class="table-card",tableOutput(ns("parametros_escenarios")))),
    h2("Diccionarios de datos"),
    p(class="chart-note","En cada variable se distingue la fuente citada, qué respalda esa fuente y de dónde salen los valores usados. La literatura puede respaldar por qué registrar un dato o cómo se relaciona con otros; no significa que haya fijado los números de estos escenarios."),
    div(class="dictionary-zone dictionary-real",
      h3("Zona 1 · Variables entregadas por la empresa"),
      p("Incluye únicamente las columnas presentes en Presto consolidado y en la sábana de materiales consolidada."),
      selectInput(ns("base_real_id"),"Base empresarial",choices=c("Presto consolidado"="presto","Sábana de materiales"="batalla")),
      div(class="table-card",tableOutput(ns("tabla_diccionario_real")))),
    div(class="dictionary-zone dictionary-simulated",
      h3("Zona 2 · Variables simuladas y derivadas"),
      p("Incluye las variables de programación, avance, órdenes, recepciones, movimientos y consumo analítico, además de las anclas empresariales conservadas en esas bases."),
      selectInput(ns("base_variable_simulada"),"Base simulada o derivada",choices=c(
        "Referencia presupuestaria Presto"="maestro_presupuesto","Programación de obra"="programacion_obra",
        "Avance de obra"="avance_obra","Órdenes de compra"="ordenes_compra","Recepciones"="recepciones",
        "Movimientos de bodega"="movimientos_bodega","Consumo analítico"="consumo_analitico")),
      p(class="chart-note","El estado resume si la regla está definida, requiere una decisión de diseño o depende de información por calibrar; no indica si la variable fue seleccionada por un modelo."),
      div(class="table-card",tableOutput(ns("tabla_diccionario_simulado"))))
  )
}

contexto_server <- function(id, datos) {
  moduleServer(id, function(input, output, session) {
    diccionario_real <- diccionario_real_dashboard()
    fichas_simulacion <- fichas_simulacion_dashboard()
    output$resumen_fuentes <- renderUI({
      presto_n <- if (is.null(datos$presto_real)) NA_integer_ else nrow(datos$presto_real)
      batalla_n <- if (is.null(datos$batalla_real)) NA_integer_ else nrow(datos$batalla_real)
      div(class = "kpi-grid",
          kpi_ui("Registros Presto consolidados", formato_numero(presto_n), "Información empresarial disponible"),
          kpi_ui("Registros sábana de materiales", formato_numero(batalla_n), "Información empresarial disponible"),
          kpi_ui("Bases operacionales simuladas", "5", "Avance, órdenes, recepciones, movimientos y consumo"))
    })
    output$calidad_real <- renderTable({
      evaluar <- function(nombre, tabla) {
        if (is.null(tabla)) return(data.frame(Base = nombre, Registros = "No disponible", `Variables informadas` = "—", `Campos totalmente vacíos` = "—", check.names = FALSE))
        celdas_vacias <- lapply(tabla, function(x) is.na(x) | trimws(as.character(x)) == "")
        columnas_vacias <- vapply(celdas_vacias, function(x) length(x) == 0L || all(x), logical(1))
        campos_informados <- tabla[, !columnas_vacias, drop = FALSE]
        data.frame(Base = nombre, Registros = nrow(tabla),
                   `Variables informadas` = ncol(campos_informados),
                   `Campos totalmente vacíos` = sum(columnas_vacias), check.names = FALSE)
      }
      presto_fuente <- if (!is.null(datos$presto_real_original)) datos$presto_real_original else datos$presto_real
      batalla_fuente <- if (!is.null(datos$batalla_real_original)) datos$batalla_real_original else datos$batalla_real
      rbind(evaluar("Presto consolidado", presto_fuente), evaluar("Sábana consolidada", batalla_fuente))
    }, striped = TRUE, bordered = FALSE, spacing = "s")
    output$imputacion_real <- renderTable({
      if (!is.null(datos$imputacion_real)) return(datos$imputacion_real)
      data.frame(Estado = "El detalle de imputación no está incluido en los datos de este módulo.", check.names = FALSE)
    }, striped = TRUE, bordered = FALSE, spacing = "s")
    output$ficha_simulacion <- renderUI({
      fila <- fichas_simulacion[fichas_simulacion$Base == input$base_simulacion_ficha, , drop=FALSE]
      if(nrow(fila)!=1) return(div(class="catalog-base-card",p("Seleccione una base para ver su ficha.")))
      div(class="catalog-base-card",
        div(class="catalog-title-row",h3(fila$Base),span(class="origin-chip origin-simulado",fila$Origen)),
        div(class="catalog-facts",
          div(strong("Por qué fue necesaria"),p(fila[["Por qué se incorporó"]])),
          div(strong("Ancla empresarial utilizada"),p(fila[["Ancla empresarial"]])),
          div(strong("Distribución o regla efectiva"),p(fila[["Regla o distribución efectivamente utilizada"]])),
          div(strong("Valores del escenario (sensibilidad)"),p(fila[["Parámetros numéricos"]])),
          div(strong("Qué respalda la literatura"),p(fila[["Respaldo de la estructura"]])),
          div(class="method-opportunity",strong("Oportunidad: "),fila$Oportunidad)))
    })
    output$parametros_escenarios <- renderTable({parametros_escenario_dashboard()},striped=TRUE,spacing="s")

    output$selector_variable_real <- renderUI({
      disponibles <- diccionario_real[diccionario_real$base_id == input$base_real_id,]
      if(!nrow(disponibles)) return(NULL)
      seleccionado <- input$variable_real_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      selectInput(session$ns("variable_real_id"),"Variable",
        choices=setNames(disponibles$variable_id,disponibles$variable_id),selected=seleccionado)
    })
    fila_variable_real <- reactive({
      disponibles <- diccionario_real[diccionario_real$base_id == input$base_real_id,]
      if(!nrow(disponibles)) return(disponibles)
      seleccionado <- input$variable_real_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      disponibles[disponibles$variable_id == seleccionado,,drop=FALSE]
    })
    output$ficha_variable_real <- renderUI({
      fila <- fila_variable_real()
      if(nrow(fila)!=1) return(div(class="catalog-variable-card",p("No hay variables disponibles para esta base.")))
      tabla <- if(input$base_real_id=="presto") datos$presto_real else datos$batalla_real
      vacios <- if(!is.null(tabla) && fila$variable_id %in% names(tabla)) sum(is.na(tabla[[fila$variable_id]]) | trimws(as.character(tabla[[fila$variable_id]]))=="") else NA_integer_
      porcentaje <- if(!is.null(tabla) && nrow(tabla)>0 && is.finite(vacios)) 100*vacios/nrow(tabla) else NA_real_
      div(class="catalog-variable-card",
        div(class="catalog-title-row",h3(fila$variable_id),span(class="variable-type-chip",fila$Tipo)),
        div(class="variable-detail-grid",
          div(strong("Definición"),p(fila$Definicion)),div(strong("Unidad"),p(fila$Unidad)),
          div(strong("Tratamiento aplicado"),p(fila$Tratamiento)),div(strong("Calidad observada"),p(if(is.finite(porcentaje)) paste0(vacios," valores vacíos (",formato_numero(porcentaje,2),"%)") else "No disponible")),
          div(class="method-opportunity",strong("Oportunidad: "),fila$Oportunidad)))
    })
    output$tabla_diccionario_real <- renderTable({
      x<-diccionario_real[diccionario_real$base_id==input$base_real_id,c("variable_id","Tipo","Unidad","Definicion","Tratamiento","Oportunidad")]
      names(x)<-c("Variable","Tipo","Unidad","Definición","Tratamiento","Oportunidad");x
    },striped=TRUE,spacing="s")

    output$selector_variable_simulada <- renderUI({
      disponibles <- datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,]
      if(!nrow(disponibles)) return(NULL)
      seleccionado <- input$variable_simulada_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      selectInput(session$ns("variable_simulada_id"),"Variable",
        choices=setNames(disponibles$variable_id,disponibles$variable_id),selected=seleccionado)
    })
    fila_variable_simulada <- reactive({
      disponibles <- datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,]
      if(!nrow(disponibles)) return(disponibles)
      seleccionado <- input$variable_simulada_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      disponibles[disponibles$variable_id==seleccionado,,drop=FALSE]
    })
    output$ficha_variable_simulada <- renderUI({
      fila<-fila_variable_simulada()
      if(nrow(fila)!=1) return(div(class="catalog-variable-card",p("No hay variables disponibles para esta base.")))
      clase<-if(grepl("real",fila$categoria_origen)) "real" else if(grepl("deriv",fila$categoria_origen)) "derivado" else "simulado"
      div(class="catalog-variable-card",
        div(class="catalog-title-row",h3(fila$variable_id),span(class=paste("origin-chip",paste0("origin-",clase)),fila$categoria_origen)),
        div(class="variable-detail-grid",
          div(strong("Definición"),p(fila$definicion)),div(strong("Tipo y unidad"),p(paste(fila$tipo,"·",fila$unidad))),
          div(strong("Cómo se generó o conservó"),p(fila$regla_generacion)),div(strong("Uso dentro del EDA"),p(fila$uso_eda)),
          div(strong("Fuente citada"),p(fila$respaldo)),
          div(strong("Tipo de respaldo y alcance"),p(paste(fila$tipo_respaldo, "—", fila$alcance_respaldo))),
          div(strong("Origen del valor actual"),p(fila$origen_valor_actual)),
          div(strong("Estado de definición/calibración"),p(fila$estado_parametro))))
    })
    output$tabla_diccionario_simulado <- renderTable({
      x<-datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,c("variable_id","tipo","unidad","categoria_origen","definicion","regla_generacion","respaldo","tipo_respaldo","alcance_respaldo","origen_valor_actual","estado_parametro")]
      x$variable_id <- gsub("lead_time", "plazo_entrega", x$variable_id, fixed=TRUE)
      x$estado_parametro <- ifelse(x$estado_parametro=="definido", "Regla definida; valor no calibrado con datos empresariales",
        ifelse(x$estado_parametro=="no aplica", "No requiere parámetro propio",
          ifelse(x$estado_parametro=="anclado_a_presto", "Valor de referencia Presto", gsub("_", " ", x$estado_parametro, fixed=TRUE))))
      names(x)<-c("Variable","Tipo","Unidad","Origen","Definición","Regla efectiva","Fuente citada","Tipo de respaldo","Qué respalda la fuente","Origen del valor actual","Estado de definición/calibración");x
    },striped=TRUE,spacing="s")
  })
}

# -----------------------------------------------------------------------------
# Pestaña 2: EDA y KPI
# -----------------------------------------------------------------------------
# División descriptiva basada en el Maestro: PRY-003 a PRY-009 tienen
# tipologías residenciales CASA/PAREO; PRY-001 y PRY-002 provienen de la
# carpeta de fuentes "Departamentos". No equivale a la clasificación DS.
eda_proyectos_por_vivienda <- list(
  Casas = sprintf("PRY-%03d", 3:9),
  Edificios = c("PRY-001", "PRY-002")
)

filtrar_eda_por_vivienda <- function(tabla, tipo_vivienda) {
  if (is.null(tabla) || !nrow(tabla) || !"proyecto_id" %in% names(tabla)) return(tabla)
  ids <- eda_proyectos_por_vivienda[[tipo_vivienda]]
  if (is.null(ids)) return(tabla[0, , drop = FALSE])
  tabla[as.character(tabla$proyecto_id) %in% ids, , drop = FALSE]
}

eda_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "section-intro", h2("Análisis exploratorio e indicadores KPI"),
        p("Vista descriptiva con filtros independientes para casas y edificios.")),
    tabsetPanel(id = ns("tipo_vivienda_eda"), selected = "Casas",
      tabPanel("Casas", value = "Casas", p("Proyectos con tipologías CASA o PAREO registradas en el Maestro.")),
      tabPanel("Edificios", value = "Edificios", p("Proyectos cuyas fuentes están agrupadas como Departamentos."))),
    uiOutput(ns("descripcion_tipo_vivienda")),
    uiOutput(ns("kpis")),
    div(class = "model-grid",
      div(class = "chart-card", h3("Compra y consumo respecto del presupuesto"), plotOutput(ns("comparacion"), height = "320px")),
      div(class = "chart-card", h3("Avance programado y observado a través del tiempo"), plotOutput(ns("avance"), height = "320px"))),
    div(class = "model-grid", style="grid-template-columns:1fr;",
      div(class="chart-card", h3("Materiales con mayor consumo estimado"),
          p(class="chart-note","Elige una unidad para comparar materiales con la misma medida."),
          selectInput(ns("unidad_material_top"), "Unidad", choices = NULL),
          plotOutput(ns("materiales_top"), height="380px")),
      div(class="chart-card", h3("Importe de materiales registrado en Presto por proyecto"),
          plotOutput(ns("presupuesto_proyectos"), height="420px")),
      div(class="chart-card", h3("Líneas de materiales consideradas por proyecto"),
          plotOutput(ns("lineas_materiales_proyecto"), height="380px"))),
    h3("Evaluación exploratoria de variables candidatas"),
        p(class="chart-note","La columna ‘Candidata’ señala variables con datos y variación suficientes para revisarse. No equivale a la selección final del modelo."),
    uiOutput(ns("resumen_universo_predictoras")),
    tags$details(class="quality-details",tags$summary("Ver el universo de variables revisado en el EDA"),
      div(class="table-card", tableOutput(ns("tabla_predictoras_eda"))))
  )
}

eda_server <- function(id, datos, filtros, comparacion, modelado, evaluacion_eda_reactiva) {
  moduleServer(id, function(input, output, session) {
    tipo_vivienda <- reactive({
      valor <- input$tipo_vivienda_eda
      if (is.null(valor) || !valor %in% names(eda_proyectos_por_vivienda)) "Casas" else valor
    })
    comp <- reactive({
      base <- filtrar_por_panel(comparacion, filtros, datos)
      filtrar_eda_por_vivienda(base, tipo_vivienda())
    })
    mod <- reactive({
      base <- modelado()
      if (is.null(base)) return(modelo_vacio_dashboard())
      base <- filtrar_por_panel(base, filtros, datos)
      filtrar_eda_por_vivienda(base, tipo_vivienda())
    })
    eval_eda <- reactive({
      base <- mod()
      if (is.null(base) || !nrow(base)) return(NULL)
      evaluar_eda_temporal(base)
    })
    output$descripcion_tipo_vivienda <- renderUI({
      if (identical(tipo_vivienda(), "Casas")) {
        p(class="chart-note", "Casas incluye proyectos con tipologías CASA o PAREO registradas en el Maestro.")
      } else {
        p(class="chart-note", "Edificios incluye los dos proyectos cuyas fuentes están agrupadas como Departamentos.")
      }
    })
    output$kpis <- renderUI({
      x <- comp(); m <- mod()
      div(class = "kpi-grid kpi-grid-four",
          kpi_ui("Proyectos", formato_numero(length(unique(x$proyecto_id))), NULL),
          kpi_ui("Materiales", formato_numero(length(unique(x$material_id))), NULL),
          kpi_ui("Compra / presupuesto", if (any(x$presupuesto>0,na.rm=TRUE)) paste0(formato_numero(median(100*x$compra[x$presupuesto>0]/x$presupuesto[x$presupuesto>0],na.rm=TRUE),1), "%") else "No disponible", NULL),
          kpi_ui("Consumo / presupuesto", if (any(x$presupuesto>0,na.rm=TRUE)) paste0(formato_numero(median(100*x$consumo_estimado[x$presupuesto>0]/x$presupuesto[x$presupuesto>0],na.rm=TRUE),1), "%") else "No disponible", NULL))
    })
    output$comparacion <- renderPlot({
      x <- comp(); validate(need(nrow(x)>0, "No hay datos para esta selección."))
      x <- x[is.finite(x$presupuesto) & x$presupuesto>0,,drop=FALSE]
      compra_pct <- 100*x$compra/x$presupuesto
      consumo_pct <- 100*x$consumo_estimado/x$presupuesto
      valores <- c(100, median(compra_pct[is.finite(compra_pct)],na.rm=TRUE),
                   median(consumo_pct[is.finite(consumo_pct)],na.rm=TRUE))
      validate(need(all(is.finite(valores)), "No hay cantidades suficientes para resumir esta selección."))
      etiquetas <- c("Presupuesto", "Compra mediana", "Consumo estimado mediano")
      limite <- max(125, ceiling(max(valores)/25)*25 + 25)
      par(mar=c(5,13,2,7), xaxs="i")
      posiciones <- barplot(valores, names.arg=etiquetas, col=c("#A8C800","#007866","#78BE20"),
        border=NA, xlim=c(0,limite), xlab="Porcentaje del presupuesto (%)", horiz=TRUE, las=1,
        cex.names=.9, axes=FALSE)
      axis(1, at=seq(0,limite,by=25), labels=paste0(seq(0,limite,by=25), "%"))
      etiquetas_valor <- vapply(valores, function(v) paste0(formato_numero(v,1), "%"), character(1))
      text(valores, posiciones, labels=etiquetas_valor, pos=4, cex=.9, xpd=NA)
      abline(v=100,lty=2,col="#DC9637",lwd=2)
    })
    output$avance <- renderPlot({
      x <- mod(); validate(need(nrow(x)>0,"No hay avance para esta selección."))
      x <- unique(x[c("proyecto_id","actividad_id","periodo","avance_programado_pct","avance_observado_pct")])
      curva <- aggregate(cbind(avance_programado_pct,avance_observado_pct)~periodo,x,mean,na.rm=TRUE)
      curva <- curva[order(curva$periodo),]
      matplot(curva$periodo,curva[c("avance_programado_pct","avance_observado_pct")],type="l",lwd=3,lty=c(2,1),
              col=c("#78BE20","#007866"),xlab="Período",ylab="Avance acumulado promedio (%)",ylim=c(0,100))
      legend("topleft",legend=c("Programado","Observado"),col=c("#78BE20","#007866"),lty=c(2,1),lwd=3,bty="n")
    })
    observe({
      unidades <- sort(unique(as.character(comp()$unidad_material)))
      unidades <- unidades[!is.na(unidades) & nzchar(unidades)]
      seleccion <- isolate(input$unidad_material_top)
      updateSelectInput(session, "unidad_material_top", choices=unidades,
                        selected=if(length(unidades) && isTRUE(seleccion %in% unidades)) seleccion else if(length(unidades)) unidades[1] else character())
    })
    output$materiales_top <- renderPlot({
      x <- comp(); unidad <- input$unidad_material_top
      validate(need(!is.null(unidad) && nzchar(unidad), "No hay unidades disponibles para esta selección."))
      x <- x[!is.na(x$unidad_material) & x$unidad_material==unidad,,drop=FALSE]
      validate(need(nrow(x)>0,"No hay materiales para esta unidad en los filtros actuales."))
      x <- aggregate(consumo_estimado ~ material_id + material_descripcion + unidad_material, x, sum, na.rm=TRUE)
      x <- x[is.finite(x$consumo_estimado) & x$consumo_estimado>0,,drop=FALSE]
      x <- x[order(x$consumo_estimado,decreasing=TRUE),,drop=FALSE]
      x <- head(x,10); validate(need(nrow(x)>0,"No hay consumo estimado positivo para esta unidad."))
      descripcion_corta <- ifelse(nchar(x$material_descripcion) > 18,
                                  paste0(substr(x$material_descripcion,1,18),"…"),
                                  x$material_descripcion)
      etiquetas <- paste0(x$material_id," · ",descripcion_corta)
      par(mar=c(5,18,2,5))
      posiciones <- seq_len(nrow(x)); xmax <- max(x$consumo_estimado)*1.18
      plot(x$consumo_estimado,posiciones,type="n",xlim=c(0,xmax),ylim=c(.5,nrow(x)+.5),
           yaxt="n",ylab="",xlab=paste("Consumo estimado (",unidad,")"))
      axis(2,at=posiciones,labels=rev(etiquetas),las=1,cex.axis=.78)
      segmentos <- rev(x$consumo_estimado)
      for(i in seq_along(segmentos)) segments(0,i,segmentos[i],i,col="#A8C800",lwd=2)
      points(segmentos,posiciones,pch=19,col="#007866",cex=1.1)
      etiquetas_valor <- vapply(segmentos, function(v) formato_numero(v,1), character(1))
      text(segmentos,posiciones,labels=etiquetas_valor,pos=4,cex=.75,xpd=NA,col="#00453B")
    })
    output$presupuesto_proyectos <- renderPlot({
      x <- datos$maestro_presupuesto
      catalogo <- unique(datos$proyectos[c("proyecto_id","nombre","clasificacion_oficial")])
      x <- merge(x,catalogo,by="proyecto_id",all.x=TRUE)
      if (!identical(filtros$clasificacion(),"Todas")) x <- x[x$clasificacion_oficial==filtros$clasificacion(),,drop=FALSE]
      if (!identical(filtros$proyecto(),"__ALL__")) x <- x[x$proyecto_id==filtros$proyecto(),,drop=FALSE]
      x <- filtrar_eda_por_vivienda(x, tipo_vivienda())
      x <- x[is.finite(x$importe_referencia) & x$importe_referencia>0,,drop=FALSE]
      agregado <- aggregate(importe_referencia ~ proyecto_id + nombre + clasificacion_oficial, x, sum, na.rm=TRUE)
      agregado <- agregado[order(agregado$importe_referencia,decreasing=TRUE),,drop=FALSE]
      agregado <- head(agregado,10); validate(need(nrow(agregado)>0,"No hay proyectos con presupuesto en esta selección."))
      etiquetas <- paste0(agregado$nombre," · ",agregado$clasificacion_oficial)
      par(mar=c(5,24,2,5))
      barplot(rev(agregado$importe_referencia/1e6),names.arg=rev(etiquetas),horiz=TRUE,las=1,
        col="#007866",border=NA,cex.names=.78,xlab="Presupuesto (millones de CLP)")
    })
    output$lineas_materiales_proyecto <- renderPlot({
      x <- datos$maestro_presupuesto
      catalogo <- unique(datos$proyectos[c("proyecto_id","nombre","clasificacion_oficial")])
      x <- merge(x,catalogo,by="proyecto_id",all.x=TRUE)
      if (!identical(filtros$clasificacion(),"Todas")) x <- x[x$clasificacion_oficial==filtros$clasificacion(),,drop=FALSE]
      if (!identical(filtros$proyecto(),"__ALL__")) x <- x[x$proyecto_id==filtros$proyecto(),,drop=FALSE]
      x <- filtrar_eda_por_vivienda(x, tipo_vivienda())
      x <- x[is.finite(x$importe_referencia) & x$importe_referencia>0,,drop=FALSE]
      validate(need(nrow(x)>0,"No hay líneas de materiales para esta selección."))
      agregado <- aggregate(material_id ~ proyecto_id + nombre + clasificacion_oficial, x, length)
      names(agregado)[4] <- "lineas_materiales"
      agregado <- agregado[order(agregado$lineas_materiales),,drop=FALSE]
      etiquetas <- paste0(agregado$nombre," · ",agregado$clasificacion_oficial)
      puntos <- rev(agregado$lineas_materiales)
      posiciones <- seq_along(puntos)
      par(mar=c(5,24,2,5))
      xmax <- max(puntos)*1.18
      plot(puntos,posiciones,type="n",xlim=c(0,xmax),ylim=c(.5,length(puntos)+.5),
        yaxt="n",ylab="",xlab="Líneas de materiales consideradas")
      axis(2,at=posiciones,labels=rev(etiquetas),las=1,cex.axis=.78)
      points(puntos,posiciones,pch=19,col="#007866",cex=1.25)
      text(puntos,posiciones,labels=vapply(puntos,formato_numero,character(1),digitos=0),
        pos=4,cex=.8,xpd=NA,col="#00453B")
    })
    output$resumen_universo_predictoras <- renderUI({
      tabla<-eval_eda()
      validate(need(!is.null(tabla),"No hay observaciones suficientes para caracterizar las variables."))
      n_total<-nrow(tabla); n_elegibles<-sum(tabla[["Candidata para selección"]]=="Sí")
      div(class="eda-category-card",strong(paste0(n_elegibles," de ",n_total," variables reúnen criterios para analizarse")),
        p("Se pide un mínimo de 20 observaciones válidas y variación. Esto habilita su revisión descriptiva; no las selecciona para el modelo. La magnitud de rho o R² tampoco es un umbral de selección."))
    })
    output$clasificacion_eda <- renderUI({
      tabla<-eval_eda()
      validate(need(!is.null(tabla),"No existe información suficiente."))
      fila<-tabla[tabla$Tipo=="Categórica",,drop=FALSE]
      if(!nrow(fila)) return(NULL)
      div(class="eda-category-card",strong("Variables categóricas"),
          p(paste0(nrow(fila)," variables revisadas; ",sum(fila[["Candidata para selección"]]=="Sí")," elegibles para selección. La asociación y los faltantes de cada una aparecen en la tabla completa.")))
    })
    output$tabla_predictoras_eda <- renderTable({
      tabla<-eval_eda(); validate(need(!is.null(tabla),"No existe información suficiente para este grupo."))
      x <- tabla[c("Fuente","Variable","Tipo","N_valido","Faltantes_pct","Evidencia","Candidata para selección","Elegibilidad","Tratamiento_faltantes")]
      names(x) <- c("Fuente", "Variable", "Tipo", "N válido en muestra EDA", "Datos ausentes en muestra EDA (%)", "Asociación descriptiva", "Candidata para selección", "Motivo", "Tratamiento para el modelo")
      x
    },striped=TRUE,spacing="s")
  })
}

# -----------------------------------------------------------------------------
# Pestaña 3: etapas y metodología
# -----------------------------------------------------------------------------
metodologia_final_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class="section-intro",h2("Etapas del proyecto y metodologías estadísticas"),p("Alcance comprometido y decisiones metodológicas defendibles.")),
    div(class="model-detail-grid",
      tags$details(class="model-detail-card",open=TRUE,
        tags$summary(span(class="model-stage","Etapa 01"),span(class="model-title","Integración, EDA y caracterización"),span(class="model-status status-candidate","Desarrollada")),
        div(class="model-detail-body",
          div(class="model-field",strong("Objetivo"),p("Integrar Presto y sábana de materiales; describir calidad, presupuesto y estructura de proyectos.")),
          div(class="model-field",strong("Métodos"),p("Depuración reproducible, frecuencias, distribuciones, razones e indicadores descriptivos.")),
          div(class="model-field",strong("Resultado"),p("Diagnóstico de las fuentes reales y demostración visual de las bases operacionales simuladas.")),
          div(class="method-opportunity",strong("Oportunidad: "),"registrar de forma integrada las variables operacionales permitirá aplicar el flujo a la gestión periódica."))),
      tags$details(class="model-detail-card",
        tags$summary(span(class="model-stage","Etapa 02"),span(class="model-title","Comparación de cantidades relacionadas"),span(class="model-status status-candidate","Implementada con simulación")),
        div(class="model-detail-body",
          div(class="model-field",strong("Unidad de análisis"),p("Proyecto–material–unidad, con presupuesto, compra y consumo estimado relacionados.")),
          div(class="model-field",strong("Prueba general"),p("Friedman, porque compara tres mediciones relacionadas sin exigir normalidad.")),
          div(class="model-field",strong("Comparaciones posteriores"),p("Wilcoxon pareado y corrección de Holm para controlar comparaciones múltiples.")),
          div(class="model-field",strong("Condición"),p("Se requieren al menos tres proyectos comparables y variación en las tres cantidades.")),
          div(class="model-references",strong("Respaldo metodológico: "),"pruebas no paramétricas para medidas relacionadas y corrección de Holm; la selección final se recalibrará con los registros operacionales."))),
      tags$details(class="model-detail-card",
        tags$summary(span(class="model-stage","Etapa 03"),span(class="model-title","Regresión lineal múltiple + MRP inicial")),
        div(class="model-detail-body",
          div(class="model-field",strong("Regresión lineal múltiple"),p("Permite estudiar la asociación entre el consumo de materiales y varias variables a la vez, para examinar cuáles se relacionan con el consumo en los proyectos analizados.")),
          div(class="model-field",strong("MRP inicial"),p("Ordena el requerimiento bruto de cada material por período, según el presupuesto y la programación, para mostrar cuándo y cuánto se requiere.")),
          div(class="model-references",tags$ul(
            tags$li(tags$a(href="https://ascelibrary.com/doi/10.1061/%28ASCE%29CO.1943-7862.0001998",target="_blank","Kar y Jha (2021): regresión en abastecimiento de construcción.")),
            tags$li(tags$a(href="https://ojs.unud.ac.id/index.php/jits/article/view/71128",target="_blank","Widhiawati et al.: planificación de requerimientos de materiales."))))))
  ))
}

metodologia_final_server <- function(id) moduleServer(id, function(input, output, session) {})

# -----------------------------------------------------------------------------
# Pestaña 4: preparación, diagnóstico y validación
# -----------------------------------------------------------------------------
diagnostico_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class="section-intro",h2("Preparación, diagnóstico y validación"),p("Pruebas e indicadores para evaluar el ajuste y sus errores.")),
    p(class="chart-note","El EDA y la comparación de variables se actualizan con los filtros. El modelo se ejecuta cuando se solicita desde el botón de la barra lateral."),
    uiOutput(ns("suficiencia")),
    div(class="table-card",h3("Diagnóstico del ajuste y revisión de supuestos"),
        p(class="chart-note","La tabla diferencia pruebas de hipótesis de indicadores descriptivos y explica cómo leer cada resultado."),
        tableOutput(ns("diag_supuestos"))),
    div(class="model-grid",
      div(class="chart-card",h3("Residuos frente a valores ajustados"),plotOutput(ns("residuos"),height="310px")),
      div(class="chart-card",h3("Gráfico Q–Q de residuos"),plotOutput(ns("qq"),height="310px"))),
    tags$details(class="quality-details",tags$summary("Ver preparación de las comparaciones y la regresión"),
      div(class="model-grid",
        div(class="table-card",h3("Etapa 02 · Preparación de la comparación"),tableOutput(ns("diag_comparacion"))),
        div(class="table-card",h3("Etapa 03 · Preparación de la regresión"),tableOutput(ns("diag_regresion")))))
  )
}

diagnostico_server <- function(id, datos, filtros, comparacion, modelado, modelo_reactivo, evaluacion_eda_reactiva) {
  moduleServer(id, function(input, output, session) {
    comp <- reactive(filtrar_por_panel(comparacion,filtros,datos)); mod <- reactive(filtrar_por_panel(modelado,filtros,datos))
    output$suficiencia <- renderUI({
      x<-comp(); m<-mod(); ajuste<-modelo_reactivo()
      div(class="kpi-grid",
        kpi_ui("Observaciones con las tres cantidades",formato_numero(sum(complete.cases(x[c("presupuesto","compra","consumo_estimado")]))),"Proyecto–material–unidad"),
        kpi_ui("Predictores del modelo",if(isTRUE(ajuste$ok)) formato_numero(sum(ajuste$seleccion[["Seleccionada en el modelo final"]] == "Sí")) else "—",if(isTRUE(ajuste$ok)) paste("Selección", ajuste$metodo_seleccion, "con AIC") else "Se define al calcular"),
        kpi_ui("Regresión disponible",if(isTRUE(ajuste$ok)) "Sí" else "Pendiente","Use el botón de cálculo lateral"))
    })
    output$diag_comparacion <- renderTable({
      x<-comp(); data.frame(Control=c("Misma unidad dentro de cada comparación","Tres cantidades por proyecto","Mínimo para prueba por material"),
        Estado=c("Se agrupa por material y unidad",paste0(sum(complete.cases(x[c("presupuesto","compra","consumo_estimado")]))," observaciones completas"),"3 proyectos comparables"),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$diag_regresion <- renderTable({
      x<-mod(); a<-modelo_reactivo()
      data.frame(Control=c("Respuesta","Universo revisado en el EDA","Predictores del modelo aplicado","Regla del modelo","Faltantes","Método aplicado","Separación temporal","Filas con respuesta y fecha","Actividades"),
        Estado=c("Consumo del período / requerimiento total (%)",
          paste0(length(etiquetas_predictoras)," variables explicativas de las fuentes y sus resúmenes temporales"),
          if(isTRUE(a$ok)) paste(a$seleccion$Variable[a$seleccion[["Seleccionada en el modelo final"]] == "Sí"], collapse = "; ") else "Las variables disponibles y con variación revisadas en el EDA",
          if(isTRUE(a$ok)) paste0("El método ", a$metodo_seleccion, " comparó modelos con AIC usando solo entrenamiento") else "Se elige Forward, Backward o Stepwise en la barra lateral y el AIC guía la búsqueda",
          "Numéricas: mediana del entrenamiento; categóricas: categoría 'Dato no informado'; se conserva la muestra temporal",
          if(isTRUE(a$ok)) a$metodo_final else "Regresión lineal múltiple; la selección se ejecuta al solicitar el cálculo",
          "70% entrenamiento, 15% validación y 15% prueba",
          sum(complete.cases(x[c("consumo_pct_requerimiento","periodo")])),length(unique(x$actividad_id))),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$diag_predictoras <- renderTable({
      tabla<-evaluacion_eda_reactiva(); validate(need(!is.null(tabla),"No hay observaciones suficientes para caracterizar las variables."));
      x <- tabla[c("Fuente","Variable","Tipo","N_valido","Faltantes_pct","Evidencia","Candidata para selección","Elegibilidad","Tratamiento_faltantes")]
      names(x) <- c("Fuente", "Variable", "Tipo", "N válido", "% faltante", "Asociación descriptiva", "Candidata para selección", "Motivo", "Tratamiento de faltantes")
      x
    },striped=TRUE,spacing="s")
    output$diag_exclusiones <- renderTable({
      data.frame(
        Variable = c("Cantidad observada del mismo período, cobertura y variables derivadas de la respuesta",
          "Cantidad de referencia total", "Llaves de evento: orden_id, línea_id, recepción_id y movimiento_id",
          "Nombre del proyecto, descripción del material y nombre de actividad",
          "Fechas y listas sin transformación", "Escenario, semilla, ejecución, origen y regla de generación",
          "Salida de consumo de bodega en el mismo período y bandera es_consumo_proxy"),
        Motivo = c("Definen o se calculan directamente desde la respuesta; incluirlas revelaría el valor que se intenta explicar.",
          "Es el denominador del consumo como porcentaje del requerimiento; se evita introducir una dependencia matemática directa. Otras variables de presupuesto permanecen como candidatas.",
          "Identifican filas y no describen condiciones operacionales; no se usan como números ni categorías predictoras.",
          "Son etiquetas duplicadas de códigos que sí se consideran como factores: proyecto_id, material_id y actividad_id.",
          "Se convierten en días desde inicio, días hasta término, mes, número de predecesoras y resúmenes previos; así quedan alineadas con el período.",
          "Escenario se aplica como filtro. Los demás campos describen la generación o trazabilidad del archivo, no la operación.",
          "Pueden incorporar el propio consumo objetivo. Se usan únicamente movimientos estrictamente previos y resúmenes de 28 días."),
        check.names=FALSE
      )
    },striped=TRUE,spacing="s")
    output$diag_supuestos <- renderTable({
      a<-modelo_reactivo()
      if (isTRUE(a$ok) && !is.null(a$diagnosticos_supuestos)) return(a$diagnosticos_supuestos)
      data.frame(`Revisión`="No disponible",`Hipótesis nula / referencia`="No aplica",Resultado=a$mensaje,Interpretación="Calcule el modelo con los filtros actuales para revisar los diagnósticos.",check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$residuos <- renderPlot({
      a<-modelo_reactivo(); validate(need(isTRUE(a$ok),a$mensaje))
      ajuste <- fitted(a$modelo); residuo <- residuals(a$modelo)
      if (length(residuo) > 6000L) { i <- unique(round(seq(1, length(residuo), length.out=6000L))); ajuste <- ajuste[i]; residuo <- residuo[i] }
      plot(ajuste,residuo,pch=19,col=grDevices::adjustcolor("#007866", alpha.f=.35),xlab="Valores ajustados",ylab="Residuos"); abline(h=0,col="#DC9637",lwd=2)
    })
    output$qq <- renderPlot({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));r<-residuals(a$modelo);if(length(r)>6000L)r<-r[unique(round(seq(1,length(r),length.out=6000L)))];qqnorm(r,pch=19,col=grDevices::adjustcolor("#007866", alpha.f=.5),main="");qqline(r,col="#DC9637",lwd=2)})
  })
}

# -----------------------------------------------------------------------------
# Pestaña 5: resultados y aplicaciones
# -----------------------------------------------------------------------------
resultados_ui <- function(id) {
  ns<-NS(id)
  tagList(
    div(class="section-intro",h2("Resultados y aplicaciones de las tres etapas"),p("Resultados reactivos a los filtros generales. Para generar resultados del modelo, usa el botón de cálculo en la barra lateral.")),
    tabsetPanel(id=ns("etapa_resultado"),
      tabPanel("Etapa 01 · EDA",uiOutput(ns("resultado_eda"))),
      tabPanel("Etapa 02 · Comparaciones",
        div(class="catalog-panel",h3("Buscar material"),
          checkboxInput(ns("solo_comparables"),"Mostrar solo materiales comparables",TRUE),
          selectizeInput(ns("material_comparacion"),"Material",choices=NULL,options=list(placeholder="Escriba código o descripción")),
          uiOutput(ns("resumen_comparables"))),
        div(class="model-grid",div(class="chart-card",h3("Comparación por proyecto"),plotOutput(ns("grafico_material"),height="350px")),
          div(class="table-card",h3("Prueba general y comparaciones posteriores"),
            p(class="chart-note","Friedman presenta el valor p global; Wilcoxon presenta los valores p pareados antes y después del ajuste de Holm."),
            tableOutput(ns("tabla_prueba")))),
        div(class="table-card",h3("Detalle de cantidades"),tableOutput(ns("detalle_material"))),
        div(class="conditional-note",strong("Recomendación de recopilación"),p("Conviene registrar cada orden con fecha, material, cantidad, precio y proveedor; cada recepción y movimiento de bodega con fecha y cantidad; y el avance observado por actividad y período. Mantener proyecto, actividad, material y unidad facilitará los cruces."))),
      tabPanel("Etapa 03 · Regresión y MRP inicial",
        uiOutput(ns("estado_modelo")),
        div(class="table-card",h3("Del EDA al modelo final"),tableOutput(ns("seleccion_variables"))),
        div(class="table-card",h3("Validación temporal del modelo lineal"),tableOutput(ns("comparacion_modelos"))),
        div(class="table-card",h3("Coeficientes del modelo seleccionado"),tableOutput(ns("coeficientes_modelo"))),
        hr(),h3("MRP inicial: requerimientos brutos"),
        selectizeInput(ns("material_mrp"),"Material para planificación",choices=NULL,options=list(placeholder="Escriba código o descripción")),
        div(class="model-grid",div(class="chart-card",h3("Requerimiento bruto por período"),plotOutput(ns("mrp_grafico"),height="330px")),
          div(class="table-card",h3("Próximos períodos"),tableOutput(ns("mrp_tabla")))),
        div(class="conditional-note",strong("Alcance del MRP inicial"),p("La serie muestra necesidades brutas. Un MRP completo requeriría inventario real, recepciones abiertas, stock de seguridad, reglas de lote y tiempos de liberación confirmados.")))
    )
  )
}

resultados_server <- function(id,datos,filtros,comparacion,modelado,modelo_reactivo) {
  moduleServer(id,function(input,output,session){
    comp<-reactive(filtrar_por_panel(comparacion,filtros,datos)); mod<-reactive(filtrar_por_panel(modelado,filtros,datos))
    opciones_comparacion_previas <- reactiveVal(NULL)
    opciones_mrp_previas <- reactiveVal(NULL)
    catalogo_comparables <- reactive({
      x <- comp()
      if (!nrow(x)) return(data.frame())
      claves <- unique(x[c("material_id","unidad_material","material_descripcion")])
      claves$proyectos_completos <- vapply(seq_len(nrow(claves)),function(i){
        z <- x[x$material_id==claves$material_id[i] & x$unidad_material==claves$unidad_material[i],,drop=FALSE]
        sum(complete.cases(z[c("presupuesto","compra","consumo_estimado")]))
      },integer(1))
      claves$comparable <- vapply(seq_len(nrow(claves)),function(i){
        z <- x[x$material_id==claves$material_id[i] & x$unidad_material==claves$unidad_material[i],,drop=FALSE]
        z <- z[complete.cases(z[c("presupuesto","compra","consumo_estimado")]),,drop=FALSE]
        nrow(z)>=3 && all(vapply(z[c("presupuesto","compra","consumo_estimado")],function(v) length(unique(v))>1,logical(1)))
      },logical(1))
      claves
    })
    observe({
      catalogo <- catalogo_comparables()
      if (isTRUE(input$solo_comparables)) catalogo <- catalogo[catalogo$comparable,,drop=FALSE]
      if (nrow(catalogo)) catalogo <- catalogo[order(catalogo$material_id,catalogo$unidad_material),,drop=FALSE]
      valores <- paste(catalogo$material_id,catalogo$unidad_material,sep="||")
      etiquetas <- paste0(catalogo$material_id," · ",catalogo$material_descripcion," [",catalogo$unidad_material,"] · ",catalogo$proyectos_completos," proyectos")
      clave_opciones <- paste(c(valores,etiquetas),collapse="\u001f")
      if (identical(clave_opciones,opciones_comparacion_previas())) return()
      seleccionado_actual <- isolate(input$material_comparacion)
      seleccionado <- if(length(valores) && seleccionado_actual %in% valores) seleccionado_actual else if(length(valores)) valores[1] else character()
      freezeReactiveValue(input,"material_comparacion")
      updateSelectizeInput(session,"material_comparacion",choices=setNames(valores,etiquetas),selected=seleccionado,server=TRUE)
      opciones_comparacion_previas(clave_opciones)
    })
    output$resumen_comparables <- renderUI({
      catalogo <- catalogo_comparables(); total <- nrow(catalogo); comparables <- sum(catalogo$comparable)
      p(class="catalog-count",paste(formato_numero(comparables),"materiales comparables de",formato_numero(total),"materiales disponibles con los filtros aplicados."))
    })
    observe({
      x <- mod()
      claves <- paste(x$material_id,x$unidad_material,sep="||")
      catalogo <- x[!duplicated(claves),c("material_id","unidad_material","material_descripcion"),drop=FALSE]
      if (nrow(catalogo)) catalogo <- catalogo[order(catalogo$material_id,catalogo$unidad_material),,drop=FALSE]
      valores <- paste(catalogo$material_id,catalogo$unidad_material,sep="||")
      etiquetas <- paste0(catalogo$material_id," · ",catalogo$material_descripcion," [",catalogo$unidad_material,"]")
      clave_opciones <- paste(c(valores,etiquetas),collapse="\u001f")
      if (identical(clave_opciones,opciones_mrp_previas())) return()
      seleccionado_actual <- isolate(input$material_mrp)
      seleccionado <- if(length(valores) && seleccionado_actual %in% valores) seleccionado_actual else if(length(valores)) valores[1] else character()
      freezeReactiveValue(input,"material_mrp")
      updateSelectizeInput(session,"material_mrp",choices=setNames(valores,etiquetas),selected=seleccionado,server=TRUE)
      opciones_mrp_previas(clave_opciones)
    })
    material_sel<-reactive({x<-comp();seleccion<-if(is.null(input$material_comparacion)) "" else input$material_comparacion;validate(need(nzchar(seleccion),"No hay materiales comparables para esta selección."));partes<-strsplit(seleccion,"\\|\\|",fixed=FALSE)[[1]];x[x$material_id==partes[1]&x$unidad_material==partes[2],,drop=FALSE]})
    prueba<-reactive(prueba_material(material_sel()))
    output$resultado_eda<-renderUI({x<-comp();tagList(
      div(class="kpi-grid",kpi_ui("Proyectos incluidos",formato_numero(length(unique(x$proyecto_id))),"Clasificación oficial"),kpi_ui("Materiales identificados",formato_numero(length(unique(x$material_id))),"Código y unidad"),kpi_ui("Escenario",tools::toTitleCase(filtros$escenario()),"Selección activa")),
      div(class="model-grid",div(class="model-card",h3("Qué se logró"),p("Integrar la estructura real de presupuesto con registros simulados de compra, recepción, bodega, consumo y avance para comprobar la trazabilidad.")),div(class="model-card",h3("Qué se recomienda registrar a la empresa"),p("Fechas y líneas de orden, recepciones, movimientos firmados, vínculo con actividad, avance observado y saldo de inventario."))))})
    output$grafico_material<-renderPlot({x<-material_sel();validate(need(nrow(x)>0,"Seleccione un material."));m<-t(as.matrix(x[c("presupuesto","compra","consumo_estimado")]));colnames(m)<-x$nombre;barplot(m,beside=TRUE,col=c("#00453B","#007866","#78BE20"),las=2,cex.names=.7,ylab=paste("Cantidad (",unique(x$unidad_material),")"));legend("topright",legend=c("Presupuesto","Compra","Consumo estimado"),fill=c("#00453B","#007866","#78BE20"),cex=.8,bty="n")})
    output$tabla_prueba<-renderTable({
      p<-prueba(); if(!isTRUE(p$ok)) return(data.frame(Resultado=p$mensaje))
      tabla<-rbind(data.frame(Comparacion="Prueba general de Friedman",`p sin ajustar`=p$friedman$p.value,`p ajustado (Holm)`=NA_real_,check.names=FALSE),p$comparaciones)
      formato_p<-function(v) vapply(v,function(valor) if(!is.finite(valor)) "—" else if(valor<0.001) "< 0,001" else formato_numero(valor,4),character(1))
      tabla$`p sin ajustar`<-formato_p(tabla$`p sin ajustar`)
      tabla$`p ajustado (Holm)`<-formato_p(tabla$`p ajustado (Holm)`)
      tabla
    },striped=TRUE,spacing="s")
    output$detalle_material<-renderTable({x<-material_sel();x[c("nombre","unidad_material","presupuesto","compra","consumo_estimado")]},digits=2,striped=TRUE,spacing="s")
    output$estado_modelo<-renderUI({a<-modelo_reactivo();estado_pendiente<-grepl("Pulse|filtros cambiaron|método cambió",a$mensaje,ignore.case=TRUE);div(class=if(isTRUE(a$ok)) "method-alert" else "conditional-note",strong(if(isTRUE(a$ok)) "Modelo lineal preliminar; revise los diagnósticos" else if(estado_pendiente) "Modelo pendiente de cálculo" else "Regresión no disponible"),p(if(isTRUE(a$ok)) paste("Método elegido:",a$metodo_final,". Fórmula:",paste(a$formula,collapse=" "),". Entrenamiento hasta",format(a$corte_entrena,"%d-%m-%Y"),", validación hasta",format(a$corte_valida,"%d-%m-%Y"),"y prueba en fechas posteriores.") else paste(a$mensaje,collapse=" ")))})
    output$seleccion_variables<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));a$seleccion},striped=TRUE,spacing="s")
    output$comparacion_modelos<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));x<-a$comparacion_modelos;names(x)<-c("Modelo","Fórmula","R²","R² ajustado","AIC","BIC","RMSE","MAE","N","Cobertura (%)");x},digits=4,striped=TRUE,spacing="s")
    output$coeficientes_modelo<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));x<-a$coeficientes[c("termino","estimacion","error_estandar","valor_p")];names(x)<-c("Término","Estimación","Error estándar","Valor p");x},digits=4,striped=TRUE,spacing="s")
    mrp<-reactive({x<-mod();req(input$material_mrp);partes<-strsplit(input$material_mrp,"\\|\\|")[[1]];x<-x[x$material_id==partes[1]&x$unidad_material==partes[2],,drop=FALSE];aggregate(cantidad_presupuestada_periodo~periodo,x,sum,na.rm=TRUE)})
    output$mrp_grafico<-renderPlot({x<-mrp();validate(need(nrow(x)>0,"Seleccione un material."));plot(x$periodo,x$cantidad_presupuestada_periodo,type="h",lwd=6,col="#007866",xlab="Semana",ylab="Requerimiento bruto del material")})
    output$mrp_tabla<-renderTable({x<-mrp();x<-x[order(x$periodo),];fechas<-x$periodo;if(!inherits(fechas,"Date")){fechas<-if(is.numeric(fechas))as.Date(fechas,origin="1970-01-01")else as.Date(as.character(fechas))};salida<-data.frame(`Semana que comienza`=format(fechas,"%d/%m/%Y"),`Requerimiento bruto`=vapply(x$cantidad_presupuestada_periodo,function(v)formato_numero(v,3),character(1)),check.names=FALSE);head(salida,12)},striped=TRUE,spacing="s")
  })
}

