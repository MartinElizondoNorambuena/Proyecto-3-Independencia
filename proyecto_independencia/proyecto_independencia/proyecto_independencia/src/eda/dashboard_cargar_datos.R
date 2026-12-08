cargar_csv <- function(path) {
  if (!file.exists(path)) stop(paste("No se encontró", path))
  read.csv(path, fileEncoding = "UTF-8-BOM", check.names = FALSE,
           stringsAsFactors = FALSE, na.strings = c("", "NA"))
}

cargar_csv_escenarios <- function(root, nombre) {
  escenarios <- c("favorable", "base", "adverso")
  tablas <- lapply(escenarios, function(escenario) {
    cargar_csv(file.path(root, escenario, nombre))
  })
  salida <- do.call(rbind, tablas)
  rownames(salida) <- NULL
  salida
}

cargar_csv_opcional <- function(path) {
  if (!file.exists(path)) return(NULL)
  cargar_csv(path)
}

cargar_datos_dashboard <- function(root = ".") {
  detalle <- file.path(root, "data", "processed", "eda_detallado")
  general <- file.path(root, "data", "processed", "eda_simulacion")
  simulados <- file.path(root, "data", "simulated")
  proyectos <- cargar_csv(file.path(detalle, "resumen_proyecto_escenario.csv"))
  proyectos$clasificacion_oficial <- as.character(proyectos$clasificacion_oficial)
  list(
    proyectos = proyectos,
    clasificaciones = cargar_csv(file.path(detalle, "resumen_clasificacion_escenario.csv")),
    actividades = cargar_csv(file.path(detalle, "resumen_actividad_escenario.csv")),
    materiales = cargar_csv(file.path(detalle, "resumen_material_escenario.csv")),
    tipologias = cargar_csv(file.path(detalle, "resumen_tipologia_escenario.csv")),
    cobertura = cargar_csv(file.path(detalle, "cobertura_dimensiones.csv")),
    trazabilidad = cargar_csv(file.path(general, "trazabilidad.csv")),
    avance = cargar_csv(file.path(general, "avance_consumo_periodo.csv")),
    controles = cargar_csv(file.path(general, "controles_consistencia.csv")),
    duplicados = cargar_csv(file.path(general, "duplicados.csv")),
    nulos = cargar_csv(file.path(general, "nulos.csv")),
    programacion = cargar_csv(file.path(simulados, "programacion_obra.csv")),
    maestro_presupuesto = cargar_csv(file.path(simulados, "maestro_presupuesto.csv")),
    avance_simulada = cargar_csv_escenarios(simulados, "avance_obra.csv"),
    ordenes = cargar_csv_escenarios(simulados, "ordenes_compra.csv"),
    recepciones = cargar_csv_escenarios(simulados, "recepciones.csv"),
    movimientos = cargar_csv_escenarios(simulados, "movimientos_bodega.csv"),
    consumo = cargar_csv_escenarios(simulados, "consumo_analitico.csv"),
    catalogo_bases = cargar_csv(file.path(root, "config", "simulacion", "bases_dashboard.csv")),
    catalogo_variables = cargar_csv(file.path(root, "config", "simulacion", "variables_dashboard.csv")),
    presto_real = cargar_csv_opcional(file.path(root, "data", "interim", "eda", "presto_consolidado.csv")),
    batalla_real = cargar_csv_opcional(file.path(root, "data", "interim", "eda", "batalla_consolidado.csv"))
  )
}
