# Verifica las nueve selecciones sobre la matriz anticipatoria.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

ruta <- "outputs/modelado_v4/seleccion_anticipatoria_v4"
manifest <- jsonlite::fromJSON(file.path(ruta, "manifest.json"), simplifyVector = FALSE)
escenarios <- c("base", "favorable", "adverso")
metodos <- c("forward", "backward", "stepwise")
stopifnot(
  grepl("Forward, Backward y Stepwise", enc2utf8(manifest$estado), fixed = TRUE),
  isFALSE(manifest$prueba_consultada),
  isFALSE(manifest$dashboard_modificado),
  isFALSE(manifest$bases_modificadas)
)
for (escenario in escenarios) {
  x <- readRDS(file.path(ruta, paste0(escenario, ".rds")))
  stopifnot(
    isFALSE(x$prueba_consultada),
    isFALSE(x$dashboard_modificado),
    isFALSE(x$bases_modificadas),
    identical(sort(names(x$modelos)), sort(metodos)),
    nrow(x$comparacion_validacion) == 3L,
    all(is.finite(x$comparacion_validacion$RMSE_validacion)),
    all(x$comparacion_validacion$N_validacion > 0),
    all(vapply(x$modelos, function(m) length(m$terminos) >= 1L, logical(1))),
    all(vapply(x$modelos, function(m) is.null(m$prueba), logical(1)))
  )
}
cat("OK: 9 selecciones anticipatorias verificadas; prueba final no consultada.\n")
