# Selección exploratoria Forward AIC para ejecutar desde la consola de R.
# El script solicita elegir la raíz del proyecto y no modifica el dashboard.

if (!file.exists("dashboard_unico.R")) {
  if (.Platform$OS.type == "windows") {
    raiz_proyecto <- utils::choose.dir(caption = "Seleccione la carpeta proyecto_independencia")
  } else {
    raiz_proyecto <- readline("Ruta de la carpeta raíz proyecto_independencia: ")
  }
  if (is.na(raiz_proyecto) || !nzchar(raiz_proyecto) ||
      !file.exists(file.path(raiz_proyecto, "dashboard_unico.R"))) {
    stop("La carpeta elegida no contiene dashboard_unico.R. Seleccione la raíz de proyecto_independencia.")
  }
  setwd(raiz_proyecto)
}

entorno_modelo <- new.env(parent = globalenv())
source("src/eda/dashboard_cargar_datos.R", local = entorno_modelo, encoding = "UTF-8")
source("src/eda/dashboard_mod_proyecto_final.R", local = entorno_modelo, encoding = "UTF-8")

# Esta versión evita buscar cada grupo de eventos desde cero, una operación
# costosa cuando la base contiene miles de combinaciones proyecto-actividad.
entorno_modelo$agregar_resumen_asof <- function(panel, eventos, claves, fecha_evento,
                                                acumuladas = character(), ultimas = character(),
                                                ventanas = list(), incluir_mismo_dia = FALSE,
                                                valores_sin_evento = list()) {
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
      gsub("\\r|\\n", " ", valor)
    })
    do.call(paste, c(partes, sep = "\034"))
  }
  clave_panel <- crear_clave(panel, claves)
  clave_eventos <- crear_clave(eventos, claves)
  grupos_panel <- split(seq_len(nrow(panel)), clave_panel)
  grupos_eventos <- split(seq_len(nrow(eventos)), clave_eventos)
  indices_eventos <- match(names(grupos_panel), names(grupos_eventos))
  fecha_panel_num <- as.numeric(as.Date(panel$periodo))
  fecha_evento_num <- as.numeric(as.Date(eventos[[fecha_evento]]))

  for (i_grupo in seq_along(grupos_panel)) {
    filas_panel <- grupos_panel[[i_grupo]]
    i_eventos <- indices_eventos[i_grupo]
    if (is.na(i_eventos)) next
    filas_evento <- grupos_eventos[[i_eventos]]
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
    for (j in seq_along(acumuladas)) {
      resultado <- numeric(length(ultimo))
      disponibles_indice <- ultimo > 0
      resultado[disponibles_indice] <- cums[[j]][ultimo[disponibles_indice]]
      panel[[names(acumuladas)[j]]][filas_panel] <- resultado
    }
    for (nombre in names(ultimas)) {
      valor <- eventos[[unname(ultimas[[nombre]])]][filas_evento]
      disponibles_indice <- ultimo > 0
      if (any(disponibles_indice)) {
        panel[[nombre]][filas_panel[disponibles_indice]] <- valor[ultimo[disponibles_indice]]
      }
    }
    for (nombre in names(ventanas)) {
      especificacion <- ventanas[[nombre]]
      valor <- suppressWarnings(as.numeric(eventos[[especificacion$fuente]][filas_evento]))
      valor[!is.finite(valor)] <- 0
      acumulado <- c(0, cumsum(valor))
      anterior <- findInterval(corte - especificacion$dias, fechas)
      panel[[nombre]][filas_panel] <- acumulado[ultimo + 1L] - acumulado[anterior + 1L]
    }
  }
  panel
}

# Escenario que se analizará. Cambie a "favorable" o "adverso" si corresponde.
ESCENARIO_MODELO <- "base"

# Los identificadores de proyecto, actividad y material sirven para organizar
# observaciones, pero no se ingresan como factores de miles de niveles.
identificadores_excluir <- c("proyecto_id", "actividad_id", "material_id")
entorno_modelo$etiquetas_predictoras <- entorno_modelo$etiquetas_predictoras[
  !names(entorno_modelo$etiquetas_predictoras) %in% identificadores_excluir
]

cat("\nCargando datos del proyecto...\n")
datos_modelo <- entorno_modelo$cargar_datos_dashboard(".")
cat("Construyendo base analítica; esta preparación puede tardar unos minutos...\n")
base_modelo <- entorno_modelo$construir_modelado(datos_modelo)
base_modelo <- base_modelo[as.character(base_modelo$escenario_id) == ESCENARIO_MODELO, , drop = FALSE]

base_modelo$periodo <- as.Date(base_modelo$periodo)
base_modelo <- base_modelo[
  complete.cases(base_modelo[c("consumo_pct_requerimiento", "periodo")]) &
    is.finite(base_modelo$consumo_pct_requerimiento) &
    base_modelo$consumo_pct_requerimiento >= 0,
  , drop = FALSE
]

if (nrow(base_modelo) < 120L || length(unique(base_modelo$actividad_id)) < 5L ||
    length(unique(base_modelo$consumo_pct_requerimiento)) < 2L) {
  stop("La base filtrada no tiene observaciones, actividades o variación suficientes para ajustar el modelo.")
}

# Separación cronológica: 70% entrenamiento, 15% validación y 15% prueba.
fechas_modelo <- sort(unique(base_modelo$periodo))
if (length(fechas_modelo) < 10L) {
  stop("Se necesitan al menos 10 períodos distintos para la partición temporal.")
}
corte_entrena <- fechas_modelo[max(1L, floor(length(fechas_modelo) * 0.70))]
corte_valida <- fechas_modelo[max(2L, floor(length(fechas_modelo) * 0.85))]
entrenamiento <- base_modelo[base_modelo$periodo <= corte_entrena, , drop = FALSE]
validacion <- base_modelo[base_modelo$periodo > corte_entrena & base_modelo$periodo <= corte_valida, , drop = FALSE]
prueba <- base_modelo[base_modelo$periodo > corte_valida, , drop = FALSE]
if (nrow(entrenamiento) < 60L || nrow(validacion) < 20L || nrow(prueba) < 20L) {
  stop("La partición temporal dejó menos de 60 filas de entrenamiento o 20 de validación/prueba.")
}

# Se evalúan todas las variables candidatas definidas, sin descartar por rho bajo.
cat("Revisando elegibilidad de predictores en entrenamiento...\n")
eda_predictores <- entorno_modelo$evaluar_predictoras_eda(entrenamiento, list(validacion, prueba))
candidatas <- eda_predictores$variable_id[
  eda_predictores[["Candidata para selección"]] == "Sí"
]
if (!length(candidatas)) stop("No hay predictores elegibles en este escenario.")

# Imputación numérica con medianas de entrenamiento y categoría explícita para faltantes.
preparados <- entorno_modelo$preparar_predictoras_modelo(
  entrenamiento, validacion, prueba, candidatas
)
entrenamiento <- preparados$entrenamiento
validacion <- preparados$validacion
prueba <- preparados$prueba

cat("\nEscenario:", ESCENARIO_MODELO,
    "\nObservaciones de entrenamiento:", nrow(entrenamiento),
    "\nPredictores candidatos:", length(candidatas), "\n")
cat("Predictores categóricos y número de niveles:\n")
for (variable in preparados$categoricas) {
  cat(" -", variable, ":", nlevels(droplevels(entrenamiento[[variable]])), "niveles\n")
}

# Solo Forward AIC: parte del intercepto y añade términos de todo el conjunto candidato.
formula_nula <- consumo_pct_requerimiento ~ 1
formula_completa <- stats::reformulate(candidatas, response = "consumo_pct_requerimiento")
modelo_nulo <- stats::lm(formula_nula, data = entrenamiento)
cat("\nIniciando Forward AIC. La consola mostrará cada paso de selección.\n")
modelo_forward <- stats::step(
  modelo_nulo,
  scope = list(lower = formula_nula, upper = formula_completa),
  direction = "forward",
  k = 2,
  trace = 1
)

# Validación temporal del modelo seleccionado.
pred_validacion <- entorno_modelo$predecir_niveles_conocidos(modelo_forward, validacion)$prediccion
validos_validacion <- is.finite(pred_validacion) & is.finite(validacion$consumo_pct_requerimiento)
if (sum(validos_validacion) < 20L) {
  stop("Forward AIC terminó, pero quedaron menos de 20 observaciones estimables en validación.")
}
error_validacion <- validacion$consumo_pct_requerimiento[validos_validacion] - pred_validacion[validos_validacion]

# Reajuste final en desarrollo (entrenamiento + validación); prueba se reserva hasta aquí.
desarrollo <- entrenamiento
validacion_desarrollo <- validacion
for (variable in preparados$categoricas) {
  desarrollo[[variable]] <- as.character(desarrollo[[variable]])
  validacion_desarrollo[[variable]] <- as.character(validacion_desarrollo[[variable]])
}
desarrollo <- rbind(desarrollo, validacion_desarrollo)
for (variable in preparados$categoricas) desarrollo[[variable]] <- factor(desarrollo[[variable]])
modelo_final_consola <- stats::lm(stats::formula(modelo_forward), data = desarrollo)

pred_prueba <- entorno_modelo$predecir_niveles_conocidos(modelo_final_consola, prueba)$prediccion
validos_prueba <- is.finite(pred_prueba) & is.finite(prueba$consumo_pct_requerimiento)
if (sum(validos_prueba) < 20L) {
  stop("El modelo terminó, pero quedaron menos de 20 observaciones estimables en la prueba temporal.")
}
error_prueba <- prueba$consumo_pct_requerimiento[validos_prueba] - pred_prueba[validos_prueba]

# Resultados legibles en la consola y objeto disponible para inspección posterior.
terminos_finales <- attr(stats::terms(modelo_final_consola), "term.labels")
tabla_beta <- as.data.frame(summary(modelo_final_consola)$coefficients)
tabla_beta$Termino <- rownames(tabla_beta)
rownames(tabla_beta) <- NULL
names(tabla_beta)[seq_len(4L)] <- c("Estimacion", "Error_estandar", "Estadistico_t", "Valor_p")

cat("\n================ MODELO SELECCIONADO ================\n")
cat("Método: Forward AIC\n")
cat("Respuesta: consumo del período / requerimiento total (%)\n")
cat("Fórmula:\n")
print(stats::formula(modelo_final_consola))
cat("Predictores retenidos:\n")
if (length(terminos_finales)) print(terminos_finales) else cat("Solo intercepto\n")
cat("\nCoeficientes beta:\n")
print(tabla_beta, row.names = FALSE, digits = 5)
cat("\nMétricas temporales:\n")
cat("Validación RMSE:", sqrt(mean(error_validacion^2)),
    "| MAE:", mean(abs(error_validacion)),
    "| N:", sum(validos_validacion),
    "| Cobertura (%):", 100 * mean(validos_validacion), "\n")
cat("Prueba RMSE:", sqrt(mean(error_prueba^2)),
    "| MAE:", mean(abs(error_prueba)),
    "| N:", sum(validos_prueba),
    "| Cobertura (%):", 100 * mean(validos_prueba), "\n")
cat("R² ajustado (desarrollo):", summary(modelo_final_consola)$adj.r.squared, "\n")
cat("AIC final:", stats::AIC(modelo_final_consola), "\n")
cat("======================================================\n")

resultado_modelo_consola <- list(
  modelo = modelo_final_consola,
  predictores = terminos_finales,
  coeficientes = tabla_beta,
  validacion = c(RMSE = sqrt(mean(error_validacion^2)), MAE = mean(abs(error_validacion)),
                 N = sum(validos_validacion), cobertura_pct = 100 * mean(validos_validacion)),
  prueba = c(RMSE = sqrt(mean(error_prueba^2)), MAE = mean(abs(error_prueba)),
             N = sum(validos_prueba), cobertura_pct = 100 * mean(validos_prueba)),
  R2_ajustado = summary(modelo_final_consola)$adj.r.squared,
  AIC = stats::AIC(modelo_final_consola)
)
assign("resultado_modelo_consola", resultado_modelo_consola, envir = .GlobalEnv)
