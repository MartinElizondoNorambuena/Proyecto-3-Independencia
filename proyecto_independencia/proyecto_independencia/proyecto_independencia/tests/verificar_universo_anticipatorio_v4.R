# Verifica el cierre del universo anticipatorio sin ajustar modelos.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

cfg <- jsonlite::fromJSON("config/modelado/elegibilidad_anticipatoria_v4.json", simplifyVector = FALSE)
ev <- jsonlite::fromJSON("docs/anexos/universo_anticipatorio_v4.json", simplifyVector = FALSE)
decisiones <- vapply(cfg$decisiones, `[[`, character(1), "decision")
variables <- vapply(cfg$decisiones, `[[`, character(1), "variable")

stopifnot(
  length(variables) == 47L,
  !anyDuplicated(variables),
  identical(cfg$respuesta, "consumo_pct_requerimiento"),
  length(cfg$terminos_principales_existentes) == 22L,
  length(cfg$terminos_principales_derivados) == 1L,
  length(cfg$terminos_a_reconstruir_estrictamente_antes_del_lunes) == 6L,
  length(cfg$sensibilidad_planificacion) == 3L,
  length(cfg$identificadores_agrupacion_no_selectores) == 4L,
  sum(decisiones == "excluida") == 11L,
  isFALSE(ev$prueba_final_consultada),
  isFALSE(ev$dashboard_modificado),
  isFALSE(ev$bases_modificadas)
)

prohibidas <- c("avance_incremental_pct", "avance_observado_pct",
                "retraso_simulado_dias", "cantidad_comprada_periodo")
principales <- unlist(cfg$terminos_principales_existentes, use.names = FALSE)
stopifnot(!any(prohibidas %in% principales))

for (escenario in c("base", "favorable", "adverso")) {
  z <- ev$auditoria_escenarios[[escenario]]
  cobertura <- z$cobertura_principales
  stopifnot(
    z$respuestas_conocidas > 0L,
    all(vapply(cobertura, function(fila) fila$n_pares >= 20L, logical(1))),
    all(vapply(cobertura, function(fila) fila$valores_distintos >= 2L, logical(1))),
    ev$ordenes_en_lunes_de_corte[[escenario]]$ordenes_en_fecha_de_corte > 0L
  )
}

invisible(parse("src/eda/auditar_universo_anticipatorio_v4.R", encoding = "UTF-8"))
cat("OK: universo anticipatorio, decisiones temporales y evidencia verificados.\n")
