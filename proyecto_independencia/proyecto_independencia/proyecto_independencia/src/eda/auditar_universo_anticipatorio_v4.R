# Audita el universo anticipatorio antes de ajustar o seleccionar modelos.
# No modifica bases, no consulta la prueba final y no toca el dashboard.

suppressWarnings(Sys.setlocale("LC_CTYPE", "Spanish_Chile.utf8"))
version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

config_path <- "config/modelado/elegibilidad_anticipatoria_v4.json"
asociativa_path <- "config/modelado/elegibilidad_asociativa_v4.json"
cfg <- jsonlite::fromJSON(config_path, simplifyVector = FALSE)
asociativa <- jsonlite::fromJSON(asociativa_path, simplifyVector = FALSE)

decisiones <- do.call(rbind, lapply(cfg$decisiones, function(x) {
  data.frame(variable = x$variable, decision = x$decision,
             disponibilidad = x$disponibilidad, motivo = x$motivo,
             stringsAsFactors = FALSE)
}))
variables_asociativas <- vapply(asociativa$decisiones, `[[`, character(1), "variable")
stopifnot(
  nrow(decisiones) == 47L,
  !anyDuplicated(decisiones$variable),
  setequal(decisiones$variable, variables_asociativas),
  identical(cfg$respuesta, asociativa$respuesta)
)

conteos_decision <- as.list(table(decisiones$decision))
esperados <- c(principal = 22L, transformar = 1L, reconstruir_previa = 6L,
               sensibilidad_planificacion = 3L, agrupacion = 4L, excluida = 11L)
observados <- vapply(names(esperados), function(x) {
  if (x %in% names(conteos_decision)) as.integer(conteos_decision[[x]]) else 0L
}, integer(1))
stopifnot(identical(unname(observados), unname(esperados)))

principales <- unlist(cfg$terminos_principales_existentes, use.names = FALSE)
sensibilidad <- unlist(cfg$sensibilidad_planificacion, use.names = FALSE)
agrupacion <- unlist(cfg$identificadores_agrupacion_no_selectores, use.names = FALSE)
prohibidas <- c("avance_incremental_pct", "avance_observado_pct",
                "retraso_simulado_dias", "cantidad_comprada_periodo")
stopifnot(
  length(principales) == 22L,
  !anyDuplicated(principales),
  !any(principales %in% prohibidas),
  !any(principales %in% sensibilidad),
  !any(principales %in% agrupacion)
)

escenarios <- c("base", "favorable", "adverso")
auditoria_escenarios <- list()
for (escenario in escenarios) {
  caso <- readRDS(file.path("outputs/modelado_v4/base_comun_unidades_v2", paste0(escenario, ".rds")))
  d <- caso$ajuste
  faltan <- setdiff(c(cfg$respuesta, principales, "movimientos_previos", "recepciones_previas"), names(d))
  if (length(faltan)) stop("Faltan variables en ", escenario, ": ", paste(faltan, collapse = ", "))
  y_conocida <- is.finite(d[[cfg$respuesta]])
  derivada <- d$movimientos_previos - d$recepciones_previas
  if (any(derivada < 0, na.rm = TRUE)) stop("Movimientos no recepción negativos en ", escenario)
  cobertura <- lapply(principales, function(variable) {
    x <- d[[variable]]
    conocida <- if (is.numeric(x)) is.finite(x) else !is.na(x) & nzchar(as.character(x))
    data.frame(variable = variable, n_ajuste = nrow(d),
               n_respuesta_conocida = sum(y_conocida),
               n_pares = sum(y_conocida & conocida),
               faltante_predictor_pct = 100 * mean(!conocida),
               valores_distintos = length(unique(x[conocida])),
               stringsAsFactors = FALSE)
  })
  cobertura <- do.call(rbind, cobertura)
  if (any(cobertura$n_pares < 20L) || any(cobertura$valores_distintos < 2L)) {
    stop("Una candidata principal no tiene cobertura o variación suficiente en ", escenario)
  }
  auditoria_escenarios[[escenario]] <- list(
    filas_ajuste = nrow(d),
    respuestas_conocidas = sum(y_conocida),
    movimientos_no_recepcion = list(
      minimo = min(derivada, na.rm = TRUE),
      maximo = max(derivada, na.rm = TRUE),
      valores_distintos = length(unique(derivada[is.finite(derivada)]))
    ),
    cobertura_principales = cobertura
  )
}

# Las órdenes con fecha igual al lunes del panel justifican reconstruir los seis
# resúmenes con desigualdad estricta fecha_orden < periodo.
ordenes_lunes <- list()
for (escenario in escenarios) {
  ruta <- file.path("data/simulated", escenario, "ordenes_compra.csv")
  ordenes <- read.csv(ruta, stringsAsFactors = FALSE, check.names = FALSE)
  caso <- readRDS(file.path("outputs/modelado_v4/base_comun_unidades_v2", paste0(escenario, ".rds")))
  fechas_panel <- unique(as.Date(caso$datos$periodo))
  fechas_orden <- as.Date(ordenes$fecha_orden)
  ordenes_lunes[[escenario]] <- list(
    ordenes_totales = nrow(ordenes),
    ordenes_en_fecha_de_corte = sum(fechas_orden %in% fechas_panel),
    fechas_de_corte_afectadas = length(unique(fechas_orden[fechas_orden %in% fechas_panel]))
  )
}
stopifnot(any(vapply(ordenes_lunes, `[[`, integer(1), "ordenes_en_fecha_de_corte") > 0L))

salida <- list(
  estado = "Universo anticipatorio cerrado; sin ajuste ni selección",
  fecha = "2026-12-02",
  respuesta = cfg$respuesta,
  instante_corte = cfg$instante_corte,
  conteos_decision = as.list(observados),
  terminos_principales_existentes = principales,
  termino_derivado = names(cfg$terminos_principales_derivados),
  terminos_a_reconstruir = names(cfg$terminos_a_reconstruir_estrictamente_antes_del_lunes),
  sensibilidad_planificacion = sensibilidad,
  identificadores_agrupacion = agrupacion,
  auditoria_escenarios = auditoria_escenarios,
  ordenes_en_lunes_de_corte = ordenes_lunes,
  prueba_final_consultada = FALSE,
  dashboard_modificado = FALSE,
  bases_modificadas = FALSE
)

destino <- "docs/anexos/universo_anticipatorio_v4.json"
jsonlite::write_json(salida, destino, pretty = TRUE, auto_unbox = TRUE,
                     na = "null", digits = 15)
cat("OK: 47 decisiones; 22 términos existentes, 1 derivado, 6 por reconstruir y 3 de sensibilidad.\n")
