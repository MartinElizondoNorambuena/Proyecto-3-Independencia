# Prepara la matriz común anticipatoria y audita rango/categorías.
# No ejecuta selección ni modelos y no modifica las bases originales.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

entrada <- "outputs/modelado_v4/base_comun_anticipatorio_v4"
salida <- "outputs/modelado_v4/matriz_anticipatoria_v4"
dir.create(salida, recursive = TRUE, showWarnings = FALSE)
escenarios <- c("base", "favorable", "adverso")

principales <- c(
  "precio_unitario_referencia", "importe_referencia", "duracion_plan_dias",
  "peso_actividad", "n_predecesoras", "dias_desde_inicio_actividad",
  "tiempo_serie_dias", "mes_periodo", "clasificacion_oficial", "unidad_material",
  "tipologia_id", "cantidad_recibida_acumulada", "lead_time_promedio_previo",
  "proporcion_entregas_parciales_previas", "recepciones_previas",
  "dias_desde_ultima_recepcion", "saldo_stock_previo", "consumo_proxy_28d_previo",
  "entradas_bodega_28d_previas", "movimientos_28d", "tipo_movimiento_previo",
  "dias_desde_ultimo_movimiento"
)
ordenes_previas <- c(
  "cantidad_ordenada_acumulada_previa", "valor_orden_acumulado_previo",
  "plazo_comprometido_promedio_previo", "ordenes_previas_estrictas",
  "dias_desde_ultima_orden_previa", "proveedor_ultimo_previo"
)
terminos <- c(principales, "movimientos_no_recepcion_previos", ordenes_previas)
respuesta <- "consumo_pct_requerimiento"
claves <- c("escenario_id", "proyecto_id", "actividad_id", "material_id", "unidad_material", "periodo")
identificadores_agrupacion <- c("proyecto_id", "material_id", "actividad_id", "partida_id")

preparar_bloque <- function(bloque, niveles_ajuste, referencias, medianas) {
  salida <- bloque
  niveles_nuevos <- list()
  for (variable in names(niveles_ajuste)) {
    valores <- as.character(salida[[variable]])
    nuevos <- is.na(valores) | !valores %in% niveles_ajuste[[variable]]
    niveles_nuevos[[variable]] <- unique(valores[nuevos])
    # Las categorías nuevas se marcan en la auditoría y se codifican con la
    # referencia aprendida solo en ajuste para conservar la misma matriz.
    valores[nuevos] <- referencias[[variable]]
    salida[[variable]] <- factor(valores, levels = niveles_ajuste[[variable]])
  }
  for (variable in setdiff(names(medianas), names(niveles_ajuste))) {
    valores <- as.numeric(salida[[variable]])
    valores[!is.finite(valores)] <- medianas[[variable]]
    salida[[variable]] <- valores
  }
  list(datos = salida, niveles_nuevos = niveles_nuevos)
}

auditoria <- list()
for (escenario in escenarios) {
  caso <- readRDS(file.path(entrada, paste0(escenario, ".rds")))
  ajuste <- caso$ajuste
  validacion <- caso$validacion
  prueba <- caso$prueba
  for (bloque_nombre in c("ajuste", "validacion", "prueba")) {
    bloque <- get(bloque_nombre)
    if (!"movimientos_no_recepcion_previos" %in% names(bloque)) {
      bloque$movimientos_no_recepcion_previos <- bloque$movimientos_previos - bloque$recepciones_previas
    }
    assign(bloque_nombre, bloque)
  }
  faltantes <- setdiff(c(terminos, respuesta), names(ajuste))
  if (length(faltantes)) stop("Faltan términos en ", escenario, ": ", paste(faltantes, collapse = ", "))

  categorias <- terminos[vapply(ajuste[terminos], function(x) is.factor(x) || is.character(x), logical(1))]
  niveles <- lapply(categorias, function(v) sort(unique(as.character(ajuste[[v]][!is.na(ajuste[[v]])]))))
  names(niveles) <- categorias
  if (any(vapply(niveles, length, integer(1)) < 2L)) stop("Factor sin variación en ", escenario)
  referencias <- vapply(categorias, function(v) {
    frecuencias <- table(factor(as.character(ajuste[[v]]), levels = niveles[[v]]))
    niveles[[v]][which.max(frecuencias)]
  }, character(1))
  medianas <- lapply(setdiff(terminos, categorias), function(v) {
    x <- as.numeric(ajuste[[v]])
    median(x[is.finite(x)])
  })
  names(medianas) <- setdiff(terminos, categorias)

  prep_validacion <- preparar_bloque(validacion, niveles, referencias, medianas)
  prep_prueba <- preparar_bloque(prueba, niveles, referencias, medianas)
  ajuste_modelo <- ajuste
  for (v in categorias) ajuste_modelo[[v]] <- factor(as.character(ajuste_modelo[[v]]), levels = niveles[[v]])

  # La matriz de predictores no debe depender de que la respuesta esté
  # informada en validación/prueba. Por eso la fórmula de diseño no contiene Y.
  formula <- reformulate(terminos)
  X <- model.matrix(formula, data = ajuste_modelo, na.action = na.fail)
  Xv <- model.matrix(formula, data = prep_validacion$datos, na.action = na.pass)
  Xt <- model.matrix(formula, data = prep_prueba$datos, na.action = na.pass)
  if (!identical(colnames(X), colnames(Xv)) || !identical(colnames(X), colnames(Xt))) stop("Columnas de matriz no coinciden en ", escenario)
  qr_x <- qr(X, tol = 1e-9, LAPACK = TRUE)
  rango <- qr_x$rank
  if (rango < ncol(X)) stop("La matriz anticipatoria no tiene rango completo en ", escenario, ": ", rango, "/", ncol(X))

  respuesta_conocida <- is.finite(ajuste_modelo[[respuesta]])
  completitud <- data.frame(
    variable = terminos,
    tipo = vapply(terminos, function(v) if (v %in% categorias) "categorica" else "numerica", character(1)),
    n_ajuste = vapply(terminos, function(v) sum(if (v %in% categorias) !is.na(ajuste_modelo[[v]]) else is.finite(ajuste_modelo[[v]])), integer(1)),
    niveles_ajuste = vapply(terminos, function(v) if (v %in% categorias) length(niveles[[v]]) else NA_integer_, integer(1)),
    stringsAsFactors = FALSE
  )
  auditoria[[escenario]] <- list(
    filas_ajuste = nrow(ajuste_modelo), filas_validacion = nrow(validacion), filas_prueba = nrow(prueba),
    respuesta_conocida_ajuste = sum(respuesta_conocida), terminos = terminos,
    columnas_matriz = ncol(X), rango_matriz = rango, rango_completo = TRUE,
    categorias = categorias, niveles_ajuste = niveles, referencias = as.list(referencias),
    categorias_nuevas_validacion = prep_validacion$niveles_nuevos,
    categorias_nuevas_prueba = prep_prueba$niveles_nuevos,
    completitud = completitud,
    columnas = colnames(X),
    filas_ajuste = as.integer(caso$filas_ajuste)
  )
  # Se guarda la matriz y los bloques preparados para el siguiente paso, no el ajuste.
  saveRDS(list(
    escenario = escenario, respuesta = respuesta, terminos = terminos,
    identificadores_agrupacion = identificadores_agrupacion,
    formula = formula, ajuste = ajuste_modelo,
    validacion = prep_validacion$datos, prueba = prep_prueba$datos,
    matriz_ajuste = X, matriz_validacion = Xv, matriz_prueba = Xt,
    referencias = referencias, niveles = niveles,
    auditoria = auditoria[[escenario]], estado = "Matriz común preparada; ningún selector ejecutado"
  ), file.path(salida, paste0(escenario, ".rds")), compress = TRUE)
  cat(escenario, ": ", ncol(X), " columnas, rango ", rango, "/", ncol(X), ".\n", sep = "")
}

manifest <- list(
  estado = "Matriz común anticipatoria preparada; selección no ejecutada",
  fecha = "2026-12-02", respuesta = respuesta, terminos = terminos,
  identificadores_agrupacion = identificadores_agrupacion, escenarios = auditoria,
  fuente = entrada, salida = salida, prueba_final_consultada = FALSE,
  dashboard_modificado = FALSE, bases_modificadas = FALSE
)
jsonlite::write_json(manifest, file.path(salida, "manifest.json"), pretty = TRUE,
                     auto_unbox = TRUE, na = "null", digits = 15)
cat("OK: matriz común anticipatoria creada sin ejecutar selectores.\n")
