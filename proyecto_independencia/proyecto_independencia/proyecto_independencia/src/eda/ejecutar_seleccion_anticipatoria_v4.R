# Ejecuta Forward, Backward y Stepwise AIC sobre la matriz anticipatoria.
# No modifica dashboard, data/raw, bases simuladas ni resultados v4 anteriores.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")
source("src/eda/seleccion_aic_v4.R", encoding = "UTF-8")

entrada <- "outputs/modelado_v4/matriz_anticipatoria_v4"
salida <- "outputs/modelado_v4/seleccion_anticipatoria_v4"
if (dir.exists(salida) && length(list.files(salida, recursive = TRUE))) {
  stop("La salida ya existe; no se sobrescribirá evidencia. Use otra ruta para repetir.")
}
dir.create(salida, recursive = TRUE, showWarnings = FALSE)
escenarios <- c("base", "favorable", "adverso")
metodos <- c("forward", "backward", "stepwise")

metricas <- function(observado, prediccion, p) {
  evaluable <- is.finite(observado) & is.finite(prediccion)
  error <- observado[evaluable] - prediccion[evaluable]
  n <- sum(evaluable)
  sse <- sum(error^2)
  sst <- sum((observado[evaluable] - mean(observado[evaluable]))^2)
  r2 <- if (sst > 0) 1 - sse / sst else NA_real_
  list(n = n, RMSE = sqrt(mean(error^2)), MAE = mean(abs(error)),
       R2 = r2, R2_ajustado = if (n > p && is.finite(r2)) 1 - (1-r2)*(n-1)/(n-p) else NA_real_,
       cobertura = 100 * mean(evaluable))
}

resumenes <- list()
for (escenario in escenarios) {
  inicio <- proc.time()[["elapsed"]]
  x <- readRDS(file.path(entrada, paste0(escenario, ".rds")))
  ajuste <- x$ajuste
  validacion <- x$validacion
  respuesta <- x$respuesta
  terminos <- x$terminos
  formula <- reformulate(terminos)
  X <- x$matriz_ajuste
  Xv <- x$matriz_validacion
  Xp <- x$matriz_prueba
  if (!identical(colnames(X), colnames(Xv)) || !identical(colnames(X), colnames(Xp))) stop("Matriz inconsistente en ", escenario)
  mapa <- data.frame(columna = colnames(X),
                     termino = c("(Intercept)", attr(terms(formula), "term.labels"))[attr(X, "assign") + 1L],
                     stringsAsFactors = FALSE)
  # Si el RDS no conserva attr(assign), reconstruirlo con model.matrix sobre ajuste.
  if (anyNA(mapa$termino)) {
    X_reconstruida <- model.matrix(formula, data = ajuste, na.action = na.fail)
    if (!identical(colnames(X), colnames(X_reconstruida))) stop("No se pudo reconstruir mapa en ", escenario)
    mapa <- data.frame(columna = colnames(X_reconstruida),
                       termino = c("(Intercept)", attr(terms(formula), "term.labels"))[attr(X_reconstruida, "assign") + 1L],
                       stringsAsFactors = FALSE)
  }
  y <- as.numeric(ajuste[[respuesta]])
  if (any(!is.finite(y))) stop("Respuesta faltante en ajuste de ", escenario)
  ctx <- comprimir_criterio_aic_v4(X, y, mapa)
  modelos <- list()
  selecciones <- list()
  for (metodo in metodos) {
    seleccion <- seleccionar_aic_v4(ctx, metodo, tolerancia = 1e-6, max_pasos = 200L)
    if (!seleccion$convergio) stop("Selección sin convergencia: ", escenario, " / ", metodo)
    indices <- seleccion$final$indices
    columnas <- sort(c(ctx$intercepto, unlist(ctx$bloques[indices], use.names = FALSE)))
    ajuste_fit <- lm.fit(X[, columnas, drop = FALSE], y)
    pred_validacion <- as.numeric(Xv[, columnas, drop = FALSE] %*% ajuste_fit$coefficients)
    ajuste_metricas <- metricas(y, as.numeric(X[, columnas, drop = FALSE] %*% ajuste_fit$coefficients), ajuste_fit$rank)
    validacion_metricas <- metricas(validacion[[respuesta]], pred_validacion, ajuste_fit$rank)
    beta <- ajuste_fit$coefficients
    names(beta) <- colnames(X)[columnas]
    modelos[[metodo]] <- list(
      metodo = metodo, terminos = seleccion$final$terminos,
      columnas = colnames(X)[columnas], beta = beta,
      n_terminos = length(seleccion$final$terminos),
      n_coeficientes = ajuste_fit$rank, RSS = sum(ajuste_fit$residuals^2),
      AIC = seleccion$final$AIC_extract,
      BIC = nrow(X) * log(sum(ajuste_fit$residuals^2) / nrow(X)) + log(nrow(X)) * ajuste_fit$rank,
      ajuste = ajuste_metricas, validacion = validacion_metricas,
      recorrido = seleccion$recorrido,
      convergio = seleccion$convergio, pasos = seleccion$pasos,
      modelos_evaluados = seleccion$modelos_unicos_evaluados
    )
    selecciones[[metodo]] <- seleccion
    cat(escenario, metodo, ": ", length(seleccion$final$terminos),
        " términos; ", seleccion$pasos, " pasos; validación RMSE ",
        format(validacion_metricas$RMSE, digits = 8), "\n", sep = "")
    flush.console()
  }
  tabla <- do.call(rbind, lapply(metodos, function(metodo) {
    z <- modelos[[metodo]]
    data.frame(Metodo = metodo, Terminos = z$n_terminos,
               Coeficientes = z$n_coeficientes, AIC = z$AIC, BIC = z$BIC,
               R2_ajuste = z$ajuste$R2_ajustado,
               RMSE_validacion = z$validacion$RMSE,
               MAE_validacion = z$validacion$MAE,
               N_validacion = z$validacion$n,
               Cobertura_validacion = z$validacion$cobertura,
               stringsAsFactors = FALSE)
  }))
  comun <- which(vapply(seq_len(nrow(tabla)), function(i) TRUE, logical(1)))
  mejor <- order(tabla$RMSE_validacion, tabla$Coeficientes, tabla$AIC)[1]
  referencia <- tabla$Metodo[mejor]
  resultado <- list(
    estado = "Selección anticipatoria ejecutada; prueba reservada solo para revisión posterior",
    escenario = escenario, respuesta = respuesta, terminos = terminos,
    metodo_referencia_validacion = referencia, comparacion_validacion = tabla,
    modelos = modelos, filas_ajuste = nrow(ajuste), filas_validacion = nrow(validacion),
    filas_prueba = nrow(x$prueba),
    cobertura_tipos = list(validacion = as.list(table(validacion$tipo_vivienda)),
                           prueba = as.list(table(x$prueba$tipo_vivienda))),
    prueba_consultada = FALSE,
    dashboard_modificado = FALSE, bases_modificadas = FALSE,
    tiempo_segundos = proc.time()[["elapsed"]] - inicio
  )
  saveRDS(resultado, file.path(salida, paste0(escenario, ".rds")), compress = TRUE)
  resumenes[[escenario]] <- list(escenario = escenario, referencia = referencia,
                                 comparacion_validacion = tabla,
                                 terminos_por_metodo = lapply(modelos, `[[`, "terminos"),
                                 tiempo_segundos = resultado$tiempo_segundos)
}

manifest <- list(
  estado = "Forward, Backward y Stepwise ejecutados sobre matriz anticipatoria comun",
  fecha = "2026-12-02", entrada = entrada, salida = salida,
  escenarios = resumenes, prueba_consultada = FALSE,
  dashboard_modificado = FALSE, bases_modificadas = FALSE,
  regla_referencia = "menor RMSE de validacion; empates por menor complejidad y AIC"
)
jsonlite::write_json(manifest, file.path(salida, "manifest.json"), pretty = TRUE,
                     auto_unbox = TRUE, na = "null", digits = 15)
cat("OK: nueve selecciones anticipatorias ejecutadas; prueba final aún reservada.\n")
