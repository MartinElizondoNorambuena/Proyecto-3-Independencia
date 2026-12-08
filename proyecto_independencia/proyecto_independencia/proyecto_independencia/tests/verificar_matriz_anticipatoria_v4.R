# Verifica la matriz común anticipatoria antes de seleccionar variables.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

ruta <- "outputs/modelado_v4/matriz_anticipatoria_v4"
manifest <- jsonlite::fromJSON(file.path(ruta, "manifest.json"), simplifyVector = FALSE)
escenarios <- c("base", "favorable", "adverso")
stopifnot(
  grepl("selecci", enc2utf8(manifest$estado), fixed = TRUE),
  isFALSE(manifest$prueba_final_consultada),
  isFALSE(manifest$dashboard_modificado),
  isFALSE(manifest$bases_modificadas),
  length(manifest$terminos) == 29L
)
for (escenario in escenarios) {
  x <- readRDS(file.path(ruta, paste0(escenario, ".rds")))
  stopifnot(
    grepl("selector", enc2utf8(x$estado), fixed = TRUE),
    ncol(x$matriz_ajuste) == 183L,
    x$auditoria$rango_completo,
    x$auditoria$rango_matriz == ncol(x$matriz_ajuste),
    nrow(x$matriz_ajuste) == nrow(x$ajuste),
    nrow(x$matriz_validacion) == nrow(x$validacion),
    nrow(x$matriz_prueba) == nrow(x$prueba),
    identical(x$terminos, unlist(manifest$terminos, use.names = FALSE))
  )
}
cat("OK: matriz anticipatoria con rango completo en 3 escenarios; selectores no ejecutados.\n")
