# Reconstruye resúmenes de órdenes estrictamente anteriores al período.
# Trabaja sobre copias analíticas RDS; nunca modifica data/simulated ni data/raw.

version_lib <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_lib)
if (dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario, .libPaths())))
if (!requireNamespace("jsonlite", quietly = TRUE)) stop("Se requiere jsonlite.")

escenarios <- c("base", "favorable", "adverso")
origen <- "outputs/modelado_v4/base_comun_unidades_v2"
destino <- "outputs/modelado_v4/base_comun_anticipatorio_v4"
dir.create(destino, recursive = TRUE, showWarnings = FALSE)

clave <- function(x) paste(x$proyecto_id, x$actividad_id, x$material_id,
                           x$unidad_material, sep = "\u001f")

reconstruir_ordenes <- function(panel, ordenes) {
  panel$periodo <- as.Date(panel$periodo)
  ordenes$fecha_orden <- as.Date(ordenes$fecha_orden)
  ordenes$fecha_comprometida <- as.Date(ordenes$fecha_comprometida)
  kp <- clave(panel)
  ko <- clave(ordenes)
  indice <- split(seq_len(nrow(ordenes)), ko)
  salida <- data.frame(
    cantidad_ordenada_acumulada_previa = numeric(nrow(panel)),
    valor_orden_acumulado_previo = numeric(nrow(panel)),
    plazo_comprometido_promedio_previo = numeric(nrow(panel)),
    ordenes_previas_estrictas = integer(nrow(panel)),
    dias_desde_ultima_orden_previa = numeric(nrow(panel)),
    proveedor_ultimo_previo = rep("Sin orden previa", nrow(panel)),
    stringsAsFactors = FALSE
  )
  for (grupo in names(indice)) {
    filas_panel <- which(kp == grupo)
    filas_orden <- indice[[grupo]]
    filas_orden <- filas_orden[order(ordenes$fecha_orden[filas_orden], ordenes$linea_id[filas_orden])]
    fechas <- ordenes$fecha_orden[filas_orden]
    cantidades <- as.numeric(ordenes$cantidad_ordenada[filas_orden])
    importes <- as.numeric(ordenes$valor_orden[filas_orden])
    plazos <- as.numeric(ordenes$fecha_comprometida[filas_orden] - fechas)
    proveedores <- as.character(ordenes$proveedor_id[filas_orden])
    cortes <- findInterval(panel$periodo[filas_panel] - 1, fechas)
    validos <- cortes > 0L
    if (!any(validos)) next
    filas <- filas_panel[validos]
    n <- cortes[validos]
    acumulado_cantidad <- cumsum(cantidades)
    acumulado_importe <- cumsum(importes)
    acumulado_plazo <- cumsum(plazos)
    salida$cantidad_ordenada_acumulada_previa[filas] <- acumulado_cantidad[n]
    salida$valor_orden_acumulado_previo[filas] <- acumulado_importe[n]
    salida$plazo_comprometido_promedio_previo[filas] <- acumulado_plazo[n] / n
    salida$ordenes_previas_estrictas[filas] <- n
    salida$dias_desde_ultima_orden_previa[filas] <- as.numeric(panel$periodo[filas] - fechas[n])
    salida$proveedor_ultimo_previo[filas] <- proveedores[n]
  }
  salida
}

resultados <- list()
for (escenario in escenarios) {
  archivo <- file.path(origen, paste0(escenario, ".rds"))
  caso <- readRDS(archivo)
  ordenes <- read.csv(file.path("data/simulated", escenario, "ordenes_compra.csv"),
                      stringsAsFactors = FALSE, check.names = FALSE)
  nuevas <- reconstruir_ordenes(caso$datos, ordenes)
  caso$datos <- cbind(caso$datos, nuevas)
  caso$parametros$universo_anticipatorio <- "ordenes estrictamente anteriores: fecha_orden < periodo"
  caso$parametros$variables_orden_reconstruidas <- names(nuevas)
  saveRDS(caso, file.path(destino, paste0(escenario, ".rds")), compress = TRUE)
  resultados[[escenario]] <- list(
    filas = nrow(caso$datos),
    ordenes = nrow(ordenes),
    ordenes_mismo_lunes_excluidas = sum(ordenes$fecha_orden %in% unique(as.Date(caso$datos$periodo))),
    filas_con_orden_previa = sum(nuevas$ordenes_previas_estrictas > 0L),
    suma_ordenes_maxima = max(nuevas$ordenes_previas_estrictas),
    nuevas = names(nuevas)
  )
  cat(escenario, ": ", nrow(caso$datos), " filas; ",
      resultados[[escenario]]$filas_con_orden_previa,
      " filas con orden estrictamente previa.\n", sep = "")
}

manifiesto <- list(
  estado = "Copias analíticas anticipatorias reconstruidas",
  fecha = "2026-12-02",
  regla = "Una orden entra en los resúmenes si y solo si fecha_orden < periodo",
  no_modifica = c("data/raw", "data/simulated", "outputs/modelado_v4/base_comun_unidades_v2", "dashboard"),
  escenarios = resultados
)
jsonlite::write_json(manifiesto, file.path(destino, "manifest.json"), pretty = TRUE,
                     auto_unbox = TRUE, na = "null", digits = 15)
cat("OK: copias anticipatorias creadas en ", destino, ".\n", sep = "")
