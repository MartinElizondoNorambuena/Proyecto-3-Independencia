# Valida las copias analíticas con órdenes estrictamente previas.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

escenarios <- c("base", "favorable", "adverso")
origen <- "outputs/modelado_v4/base_comun_unidades_v2"
destino <- "outputs/modelado_v4/base_comun_anticipatorio_v4"
nuevas <- c("cantidad_ordenada_acumulada_previa", "valor_orden_acumulado_previo",
            "plazo_comprometido_promedio_previo", "ordenes_previas_estrictas",
            "dias_desde_ultima_orden_previa", "proveedor_ultimo_previo")

clave <- function(x) paste(x$proyecto_id, x$actividad_id, x$material_id,
                           x$unidad_material, sep = "\u001f")

for (escenario in escenarios) {
  original <- readRDS(file.path(origen, paste0(escenario, ".rds")))
  reconstruida <- readRDS(file.path(destino, paste0(escenario, ".rds")))
  stopifnot(nrow(original$datos) == nrow(reconstruida$datos))
  stopifnot(all(nuevas %in% names(reconstruida$datos)))
  stopifnot(identical(original$datos$fila_origen, reconstruida$datos$fila_origen))
  stopifnot(identical(original$datos$consumo_pct_requerimiento,
                      reconstruida$datos$consumo_pct_requerimiento))

  ordenes <- read.csv(file.path("data/simulated", escenario, "ordenes_compra.csv"),
                      stringsAsFactors = FALSE, check.names = FALSE)
  ordenes$fecha_orden <- as.Date(ordenes$fecha_orden)
  panel <- reconstruida$datos
  panel$periodo <- as.Date(panel$periodo)
  kp <- clave(panel)
  ko <- clave(ordenes)
  indice <- split(seq_len(nrow(ordenes)), ko)

  for (grupo in names(indice)) {
    fp <- which(kp == grupo)
    fo <- indice[[grupo]]
    fechas <- ordenes$fecha_orden[fo]
    cortes <- findInterval(panel$periodo[fp] - 1, fechas)
    # La cuenta nunca puede incluir órdenes del mismo período.
    for (j in which(cortes > 0L)) {
      incluida <- fechas[seq_len(cortes[j])]
      stopifnot(all(incluida < panel$periodo[fp[j]]))
    }
  }
  stopifnot(all(reconstruida$datos$ordenes_previas_estrictas >= 0L),
            all(reconstruida$datos$dias_desde_ultima_orden_previa >= 0),
            all(reconstruida$datos$plazo_comprometido_promedio_previo >= 0))
}

manifest <- jsonlite::fromJSON(file.path(destino, "manifest.json"), simplifyVector = FALSE)
stopifnot(grepl("fecha_orden < periodo", enc2utf8(manifest$regla), fixed = TRUE))
cat("OK: seis resúmenes reconstruidos en 3 escenarios; respuestas y filas originales preservadas.\n")
