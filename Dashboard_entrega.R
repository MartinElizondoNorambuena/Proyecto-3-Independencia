# ==============================================================================
# DASHBOARD ÚNICO — PROYECTO 03
# De la orden de compra macro a la compra por avance de obra
# Autores: Martín Elizondo Norambuena y Francisca Aravena Garrido
# Ramo: Consultoría Estadística II | Profesor guía: José Zúñiga Núñez
# Universidad Católica del Maule
# ==============================================================================
# Contiene todo el código R del dashboard. Las bases, catálogos y el logo siguen
# como archivos externos. No modifica data/raw. Las pruebas y la regresión usan datos simulados autorizados y se rotulan como demostración metodológica.
# ==============================================================================

# ==============================================================================
# 01 · INSTALACIÓN Y CARGA DE LIBRERÍAS
# Instala desde CRAN únicamente las librerías faltantes y luego las carga.
# ==============================================================================
# Se utiliza la biblioteca personal para no requerir permisos de administrador.
# En Windows se prioriza la ruta estándar del perfil. Algunas aplicaciones
# cambian LOCALAPPDATA o R_LIBS_USER por una carpeta aislada aunque los paquetes
# ya estén instalados en AppData/Local/R/win-library.
version_biblioteca <- paste(R.version$major, strsplit(R.version$minor, "[.]")[[1]][1], sep = ".")
if (.Platform$OS.type == "windows") {
  biblioteca_estandar <- file.path(Sys.getenv("USERPROFILE"), "AppData", "Local", "R", "win-library", version_biblioteca)
  biblioteca_configurada <- path.expand(Sys.getenv("R_LIBS_USER"))
  biblioteca_usuario <- biblioteca_estandar
  if (!nzchar(Sys.getenv("USERPROFILE")) && nzchar(biblioteca_configurada)) biblioteca_usuario <- biblioteca_configurada
} else {
  biblioteca_usuario <- path.expand(Sys.getenv("R_LIBS_USER"))
  if (!nzchar(biblioteca_usuario)) biblioteca_usuario <- file.path(path.expand("~"), "R", paste0("library-", version_biblioteca))
}
if (!dir.exists(biblioteca_usuario)) dir.create(biblioteca_usuario, recursive = TRUE, showWarnings = FALSE)
.libPaths(unique(c(biblioteca_usuario, .libPaths())))

instalar_y_cargar_librerias <- function(paquetes = c("shiny", "htmltools", "jsonlite")) {
  faltantes <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
  if (length(faltantes) > 0) {
    message("Se instalarán las librerías faltantes: ", paste(faltantes, collapse = ", "))
    install.packages(faltantes, repos = "https://cloud.r-project.org", dependencies = TRUE, lib = biblioteca_usuario)
  }
  no_disponibles <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
  if (length(no_disponibles) > 0) stop("No fue posible instalar o cargar: ", paste(no_disponibles, collapse = ", "), ". Compruebe internet y vuelva a ejecutar.")
  # jsonlite se usa con el prefijo jsonlite:: y no se adjunta, porque su
  # función validate() ocultaría shiny::validate() dentro de los módulos.
  paquetes_adjuntar <- setdiff(paquetes, "jsonlite")
  invisible(lapply(paquetes_adjuntar, library, character.only = TRUE))
}
instalar_y_cargar_librerias()

# ==============================================================================
# 02 · SELECCIÓN Y VALIDACIÓN DE LA CARPETA DEL PROYECTO
# Si el script está dentro del proyecto, usa automáticamente esa carpeta. Solo
# abre un selector cuando no logra encontrarla. Debe contener
# el script del dashboard, data, config, outputs, src y www.
# ==============================================================================
archivos_minimos_dashboard <- c(
  "data/processed/eda_detallado/resumen_proyecto_escenario.csv",
  "data/processed/eda_detallado/resumen_actividad_escenario.csv",
  "data/processed/eda_simulacion/controles_consistencia.csv",
  "data/simulated/maestro_presupuesto.csv",
  "data/simulated/programacion_obra.csv",
  "data/simulated/base/ordenes_compra.csv",
  "data/simulated/base/recepciones.csv",
  "data/simulated/base/movimientos_bodega.csv",
  "data/simulated/base/consumo_analitico.csv",
  "config/simulacion/bases_dashboard.csv",
  "config/simulacion/variables_dashboard.csv",
  "src/eda/dashboard_modelos_guardados_v4.R",
  "outputs/modelado_v4/seleccion_aic_v4/base/resultados_seleccion.rds",
  "outputs/modelado_v4/seleccion_aic_v4/favorable/resultados_seleccion.rds",
  "outputs/modelado_v4/seleccion_aic_v4/adverso/resultados_seleccion.rds",
  "outputs/modelado_v4/revision_sensibilidad_sin_incremento_v4_v2/resumen.json",
  "www/logo_independencia.png"
)
es_carpeta_dashboard <- function(ruta) {
  is.character(ruta) && length(ruta) == 1 && !is.na(ruta) && dir.exists(ruta) && all(file.exists(file.path(ruta, archivos_minimos_dashboard)))
}
faltantes_carpeta_dashboard <- function(ruta) {
  if (!is.character(ruta) || length(ruta) != 1 || is.na(ruta) || !dir.exists(ruta)) return(archivos_minimos_dashboard)
  archivos_minimos_dashboard[!file.exists(file.path(ruta, archivos_minimos_dashboard))]
}
obtener_ruta_del_script <- function() {
  argumento <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(argumento) > 0) return(dirname(normalizePath(sub("^--file=", "", argumento[1]), mustWork = FALSE)))
  marcos <- sys.frames()
  candidatos <- vapply(marcos, function(marco) if (!is.null(marco$ofile)) as.character(marco$ofile) else NA_character_, character(1))
  candidatos <- candidatos[!is.na(candidatos) & nzchar(candidatos)]
  if (length(candidatos) > 0) return(dirname(normalizePath(tail(candidatos, 1), mustWork = FALSE)))
  normalizePath(getwd(), mustWork = FALSE)
}
buscar_raiz_dashboard <- function(ruta_inicial, profundidad_max = 3L) {
  ruta_inicial <- normalizePath(ruta_inicial, winslash = "/", mustWork = FALSE)
  frontera <- ruta_inicial
  visitados <- character(0)
  for (nivel in 0:as.integer(profundidad_max)) {
    frontera <- unique(frontera[dir.exists(frontera) & !frontera %in% visitados])
    if (!length(frontera)) break
    encontrados <- frontera[vapply(frontera, es_carpeta_dashboard, logical(1))]
    if (length(encontrados)) return(encontrados[1])
    visitados <- unique(c(visitados, frontera))
    if (nivel < profundidad_max) {
      frontera <- unique(unlist(lapply(frontera, function(ruta) {
        tryCatch(list.dirs(ruta, recursive = FALSE, full.names = TRUE), error = function(e) character(0))
      }), use.names = FALSE))
    }
  }
  NA_character_
}
seleccionar_carpeta_dashboard <- function() {
  carpeta_script <- obtener_ruta_del_script()
  raiz_automatica <- buscar_raiz_dashboard(carpeta_script)
  # Si el archivo ejecutado ya pertenece a una copia completa, no se solicita
  # escogerla nuevamente.
  if (!is.na(raiz_automatica)) return(raiz_automatica)
  if (interactive() && .Platform$OS.type == "windows") {
    seleccion <- utils::choose.dir(default = carpeta_script, caption = "Seleccione la carpeta raíz que contiene el dashboard, data, config, outputs, src y www")
    if (!is.na(seleccion) && nzchar(seleccion)) {
      raiz <- buscar_raiz_dashboard(seleccion)
      if (!is.na(raiz)) return(raiz)
      faltantes <- faltantes_carpeta_dashboard(seleccion)
      detalle <- paste(utils::head(faltantes, 8L), collapse = "\n - ")
      adicionales <- if (length(faltantes) > 8L) paste0("\n... y ", length(faltantes) - 8L, " archivo(s) más.") else ""
      stop(
        "La carpeta seleccionada no contiene la estructura completa:\n",
        normalizePath(seleccion, winslash = "/", mustWork = FALSE),
        "\n\nFaltan, entre otros:\n - ", detalle, adicionales,
        "\n\nSeleccione la carpeta raíz completa que contiene dashboard_unico.R (o dashboard_u3Final.R)."
      )
    }
  }
  if (interactive()) {
    message("Seleccione dashboard_unico.R, dashboard_u3Final.R o cualquier archivo ubicado en la carpeta raíz.")
    archivo <- file.choose()
    raiz <- buscar_raiz_dashboard(dirname(archivo))
    if (!is.na(raiz)) return(raiz)
  }
  stop("No se encontró la carpeta completa: debe contener el dashboard, data, config, outputs, src y www.")
}
raiz_proyecto <- seleccionar_carpeta_dashboard()
setwd(raiz_proyecto)
message("Carpeta del dashboard: ", normalizePath(raiz_proyecto, winslash = "/"))
ruta_recursos_dashboard <- normalizePath(file.path(raiz_proyecto, "www"), winslash = "/", mustWork = TRUE)
if ("dashboard-assets" %in% names(shiny::resourcePaths())) shiny::removeResourcePath("dashboard-assets")
shiny::addResourcePath("dashboard-assets", ruta_recursos_dashboard)
# R 4.6 en Windows puede iniciar con la categoría LC_CTYPE en "C" aunque los
# archivos estén guardados en UTF-8. Se activa una variante UTF-8 disponible
# antes de leer los módulos auxiliares; no cambia los datos ni sus cálculos.
if (.Platform$OS.type == "windows" && identical(Sys.getlocale("LC_CTYPE"), "C")) {
  for (configuracion_utf8 in c("Spanish_Chile.utf8", "English_United States.utf8")) {
    resultado_locale <- try(Sys.setlocale("LC_CTYPE", configuracion_utf8), silent = TRUE)
    if (!inherits(resultado_locale, "try-error") && !is.na(resultado_locale)) break
  }
}
source("src/eda/dashboard_modelos_guardados_v4.R", encoding="UTF-8")

# ==============================================================================
# 03 · CARGA Y VALIDACIÓN DE LAS BASES
# ==============================================================================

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

homologar_unidad_material <- function(x) {
  original <- trimws(as.character(x))
  # Respetar la codificacion nativa/latin1 de R antes de transliterar.
  # Sin enc2utf8, Galon/Dia con tildes pueden convertirse en NA en Windows.
  texto_utf8 <- enc2utf8(original)
  ascii <- iconv(texto_utf8, from = "UTF-8", to = "ASCII//TRANSLIT")
  conservar <- is.na(ascii) & !is.na(original)
  ascii[conservar] <- texto_utf8[conservar]
  clave <- toupper(gsub("[[:space:]]+", " ", ascii))
  equivalencias <- c(GALON = "Galón", GALONES = "Galón", JUEGO = "Juego",
                     KG = "kg", M2 = "m²", M3 = "m³", DIA = "Día", GLOBAL = "Global")
  salida <- unname(equivalencias[clave])
  salida[is.na(salida)] <- clave[is.na(salida)]
  salida[is.na(original) | !nzchar(original)] <- NA_character_
  salida
}

imputar_faltantes_empresariales <- function(presto, batalla) {
  vacio <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  presto_analisis <- presto
  batalla_analisis <- batalla
  if (!is.null(presto_analisis) && "Unidad" %in% names(presto_analisis)) {
    presto_analisis$Unidad <- homologar_unidad_material(presto_analisis$Unidad)
  }
  if (!is.null(batalla_analisis) && "Unidad" %in% names(batalla_analisis)) {
    batalla_analisis$Unidad <- homologar_unidad_material(batalla_analisis$Unidad)
  }

  codigos <- character(0)
  unidades <- character(0)
  if (!is.null(presto_analisis) && all(c("Codigo", "Unidad") %in% names(presto_analisis))) {
    codigos <- c(codigos, as.character(presto_analisis$Codigo))
    unidades <- c(unidades, as.character(presto_analisis$Unidad))
  }
  if (!is.null(batalla_analisis) && all(c("Recurso", "Unidad") %in% names(batalla_analisis))) {
    codigos <- c(codigos, as.character(batalla_analisis$Recurso))
    unidades <- c(unidades, as.character(batalla_analisis$Unidad))
  }
  validos <- !is.na(codigos) & nzchar(codigos) & !is.na(unidades) & nzchar(unidades) & unidades != "UNIDAD NO INFORMADA"
  por_codigo <- split(unidades[validos], codigos[validos])
  mapa_unidades <- vapply(names(por_codigo), function(codigo) {
    valores <- unique(por_codigo[[codigo]])
    if (length(valores) == 1L) valores[[1]] else NA_character_
  }, character(1))
  mapa_unidades <- mapa_unidades[!is.na(mapa_unidades)]

  agrupacion_n <- unidad_presto_n <- unidad_presto_desde_codigo <- unidad_presto_sin_fuente <- 0L
  unidad_batalla_n <- unidad_batalla_desde_codigo <- unidad_batalla_sin_fuente <- 0L
  if (!is.null(presto_analisis) && "Agrupacion" %in% names(presto_analisis)) {
    faltan <- vacio(presto_analisis$Agrupacion)
    agrupacion_n <- sum(faltan)
    presto_analisis$Agrupacion[faltan] <- "Dato no informado"
  }
  if (!is.null(presto_analisis) && all(c("Codigo", "Unidad") %in% names(presto_analisis))) {
    faltan <- vacio(presto$Unidad)
    unidad_presto_n <- sum(faltan)
    codigo <- as.character(presto_analisis$Codigo[faltan])
    inferidas <- unname(mapa_unidades[codigo])
    se_infiere <- !is.na(inferidas) & nzchar(inferidas)
    unidad_presto_desde_codigo <- sum(se_infiere)
    unidad_presto_sin_fuente <- sum(!se_infiere)
    presto_analisis$Unidad[faltan] <- ifelse(se_infiere, inferidas, "Unidad no informada")
  }
  if (!is.null(batalla_analisis) && all(c("Recurso", "Unidad") %in% names(batalla_analisis))) {
    faltan <- vacio(batalla$Unidad)
    unidad_batalla_n <- sum(faltan)
    codigo <- as.character(batalla_analisis$Recurso[faltan])
    inferidas <- unname(mapa_unidades[codigo])
    se_infiere <- !is.na(inferidas) & nzchar(inferidas)
    unidad_batalla_desde_codigo <- sum(se_infiere)
    unidad_batalla_sin_fuente <- sum(!se_infiere)
    batalla_analisis$Unidad[faltan] <- ifelse(se_infiere, inferidas, "Unidad no informada")
  }

  fila <- function(base, variable, n_vacios, n_fuente, n_sin_fuente, regla) {
    data.frame(Base = base, Variable = variable, `Vacíos originales` = n_vacios,
      `Imputados desde valor conocido` = n_fuente,
      `Marcados sin valor suficiente` = n_sin_fuente,
      `Tratamiento en la copia de análisis` = regla, check.names = FALSE)
  }
  resumen <- rbind(
    fila("Presto consolidado", "Agrupacion", agrupacion_n, 0L, agrupacion_n,
      "Categoría ‘Dato no informado’; no se asigna una agrupación inventada."),
    fila("Presto consolidado", "Unidad", unidad_presto_n, unidad_presto_desde_codigo, unidad_presto_sin_fuente,
      "Se copia la unidad solo si el mismo código tiene una única unidad conocida; los demás quedan como ‘Unidad no informada’."),
    fila("Sábana consolidada", "Unidad", unidad_batalla_n, unidad_batalla_desde_codigo, unidad_batalla_sin_fuente,
      "Se usa una unidad conocida del mismo código solo si existe; si no, queda ‘Unidad no informada’."),
    fila("Sábana consolidada", "Validación", if (!is.null(batalla) && "Validación" %in% names(batalla)) sum(vacio(batalla$Validación)) else 0L, 0L, 0L,
      "Columna de revisión completamente vacía; no se inventa contenido."),
    fila("Sábana consolidada", "Observación", if (!is.null(batalla) && "Observación" %in% names(batalla)) sum(vacio(batalla$Observación)) else 0L, 0L, 0L,
      "Columna de revisión completamente vacía; no se inventa contenido.")
  )
  list(presto = presto_analisis, batalla = batalla_analisis, resumen = resumen)
}

cargar_datos_dashboard <- function(root = ".") {
  detalle <- file.path(root, "data", "processed", "eda_detallado")
  general <- file.path(root, "data", "processed", "eda_simulacion")
  simulados <- file.path(root, "data", "simulated")
  proyectos <- cargar_csv(file.path(detalle, "resumen_proyecto_escenario.csv"))
  proyectos$clasificacion_oficial <- as.character(proyectos$clasificacion_oficial)
  presto_original <- cargar_csv_opcional(file.path(root, "data", "interim", "eda", "presto_consolidado.csv"))
  batalla_original <- cargar_csv_opcional(file.path(root, "data", "interim", "eda", "batalla_consolidado.csv"))
  empresariales <- imputar_faltantes_empresariales(presto_original, batalla_original)
  normalizar_unidad <- function(tabla) {
    if (!is.null(tabla) && "unidad_material" %in% names(tabla)) tabla$unidad_material <- homologar_unidad_material(tabla$unidad_material)
    tabla
  }
  maestro <- cargar_csv(file.path(simulados, "maestro_presupuesto.csv"))
  programacion <- cargar_csv(file.path(simulados, "programacion_obra.csv"))
  avance <- cargar_csv_escenarios(simulados, "avance_obra.csv")
  ordenes <- cargar_csv_escenarios(simulados, "ordenes_compra.csv")
  recepciones <- cargar_csv_escenarios(simulados, "recepciones.csv")
  movimientos <- cargar_csv_escenarios(simulados, "movimientos_bodega.csv")
  consumo <- cargar_csv_escenarios(simulados, "consumo_analitico.csv")
  list(
    proyectos = proyectos,
    clasificaciones = cargar_csv(file.path(detalle, "resumen_clasificacion_escenario.csv")),
    actividades = cargar_csv(file.path(detalle, "resumen_actividad_escenario.csv")),
    materiales = cargar_csv(file.path(detalle, "resumen_material_escenario.csv")),
    tipologias = cargar_csv(file.path(detalle, "resumen_tipologia_escenario.csv")),
    cobertura = cargar_csv(file.path(detalle, "cobertura_dimensiones.csv")),
    trazabilidad = cargar_csv(file.path(general, "trazabilidad.csv")),
    avance = normalizar_unidad(cargar_csv(file.path(general, "avance_consumo_periodo.csv"))),
    controles = cargar_csv(file.path(general, "controles_consistencia.csv")),
    duplicados = cargar_csv(file.path(general, "duplicados.csv")),
    nulos = cargar_csv(file.path(general, "nulos.csv")),
    programacion = normalizar_unidad(programacion),
    maestro_presupuesto = normalizar_unidad(maestro),
    avance_simulada = normalizar_unidad(avance),
    ordenes = normalizar_unidad(ordenes),
    recepciones = normalizar_unidad(recepciones),
    movimientos = normalizar_unidad(movimientos),
    consumo = normalizar_unidad(consumo),
    catalogo_bases = cargar_csv(file.path(root, "config", "simulacion", "bases_dashboard.csv")),
    catalogo_variables = cargar_csv(file.path(root, "config", "simulacion", "variables_dashboard.csv")),
    presto_real = empresariales$presto,
    batalla_real = empresariales$batalla,
    presto_real_original = presto_original,
    batalla_real_original = batalla_original,
    imputacion_real = empresariales$resumen
  )
}

# ==============================================================================
# 04 · FILTROS GLOBALES
# ==============================================================================

filtros_globales_ui <- function(id) {
  ns <- NS(id)
  tagList(
    h2("Filtros"),
    selectInput(ns("escenario_id"), "Escenario",
                choices = c("Favorable" = "favorable", "Base" = "base", "Adverso" = "adverso"),
                selected = "base"),
    uiOutput(ns("ayuda_escenario")),
    selectInput(ns("clasificacion_oficial"), "Tipo de proyecto",
                choices = c("Todas", "DS19", "DS49", "DS01", "Inmobiliaria"),
                selected = "Todas"),
    selectInput(ns("proyecto_id"), "Proyecto", choices = c("Todos los proyectos" = "__ALL__")),
    uiOutput(ns("estado_filtro")),
    hr(),
    p(class = "filter-help", "Los proyectos se actualizan según el tipo seleccionado."),
    p(class = "filter-help", "Los filtros se aplican a EDA, diagnóstico y resultados; contexto y diccionarios tienen selectores propios."),
    p(class = "filter-help", "La regresión usa resultados precalculados para el escenario elegido. El método de referencia se determina con la validación temporal; tipo de proyecto y proyecto no reajustan sus coeficientes.")
  )
}

filtros_globales_server <- function(id, proyectos) {
  moduleServer(id, function(input, output, session) {
    catalogo <- unique(proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])

    observeEvent(input$clasificacion_oficial, {
      clase <- input$clasificacion_oficial
      disponibles <- if (identical(clase, "Todas")) catalogo else catalogo[catalogo$clasificacion_oficial == clase, ]
      sin_datos <- nrow(disponibles) == 0
      choices <- if (sin_datos) {
        c("Sin proyectos disponibles" = "__NONE__")
      } else {
        encabezado <- if (identical(clase, "Todas")) "Todos los proyectos" else "Todos los proyectos de esta clasificación"
        c(setNames("__ALL__", encabezado), setNames(disponibles$proyecto_id, disponibles$nombre))
      }
      updateSelectInput(session, "proyecto_id", choices = choices, selected = if (sin_datos) "__NONE__" else "__ALL__")
      session$sendCustomMessage("toggle-project", list(id = session$ns("proyecto_id"), disabled = sin_datos))
    }, ignoreInit = FALSE)

    output$estado_filtro <- renderUI({
      if (identical(input$clasificacion_oficial, "DS01"))
        div(class = "empty-filter", strong("Sin proyectos DS01"), p("La entrega actual no contiene proyectos de esta clasificación."))
    })

    output$ayuda_escenario <- renderUI({
      textos <- c(
        favorable = "Menores retrasos, plazos y variabilidad simulada.",
        base = "Condiciones intermedias para demostrar el flujo analítico.",
        adverso = "Mayores retrasos, plazos, parcialidad y variabilidad simulada."
      )
      div(class = paste("scenario-help", paste0("scenario-", input$escenario_id)), textos[[input$escenario_id]])
    })

    list(
      escenario = reactive(input$escenario_id),
      clasificacion = reactive(input$clasificacion_oficial),
      proyecto = reactive(input$proyecto_id),
      hay_datos = reactive(!identical(input$proyecto_id, "__NONE__"))
    )
  })
}

# ==============================================================================
# 05 · CINCO PESTAÑAS Y ANÁLISIS ESTADÍSTICOS
# ==============================================================================

# Módulos finales del dashboard: cinco pestañas y análisis reproducibles.
# Las pruebas y la regresión usan datos simulados autorizados. Sus resultados
# demuestran el procedimiento y no constituyen evidencia empírica de la empresa.

formato_numero <- function(x, digitos = 0) {
  if (!length(x) || !is.finite(x[1])) return("No disponible")
  format(round(x[1], digitos), big.mark = ".", decimal.mark = ",", scientific = FALSE, trim = TRUE)
}

formato_dinero <- function(x) {
  if (!length(x) || !is.finite(x[1])) return("No disponible")
  paste0("$", formato_numero(x / 1e6, 1), " MM")
}

kpi_ui <- function(etiqueta, valor, ayuda = NULL) {
  div(class = "kpi-card", span(class = "kpi-label", etiqueta),
      span(class = "kpi-value", valor),
      if (!is.null(ayuda) && nzchar(ayuda)) span(class = "kpi-help", ayuda))
}

aviso_simulacion_ui <- function() {
  div(class = "simulation-banner",
      strong("Resultados metodológicos con datos simulados"),
      p("Las pruebas, coeficientes y métricas permiten demostrar el flujo analítico y reconocer qué registros operacionales son prioritarios para su aplicación."))
}

modelo_vacio_dashboard <- function() {
  data.frame(
    escenario_id=character(), proyecto_id=character(), actividad_id=character(),
    material_id=character(), unidad_material=character(), periodo=as.Date(character()),
    avance_programado_pct=numeric(), avance_observado_pct=numeric(),
    avance_incremental_pct=numeric(), consumo_pct_requerimiento=numeric(),
    actividad_nombre=character(), stringsAsFactors=FALSE
  )
}

filtrar_por_panel <- function(tabla, filtros, datos) {
  if (is.null(tabla)) return(modelo_vacio_dashboard())
  if (!nrow(tabla) || !isTRUE(filtros$hay_datos())) return(tabla[0, , drop = FALSE])
  salida <- tabla
  if ("escenario_id" %in% names(salida)) salida <- salida[salida$escenario_id == filtros$escenario(), , drop = FALSE]
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  if (!"clasificacion_oficial" %in% names(salida) && "proyecto_id" %in% names(salida)) {
    salida <- merge(salida, catalogo, by = "proyecto_id", all.x = TRUE)
  }
  if (!identical(filtros$clasificacion(), "Todas") && "clasificacion_oficial" %in% names(salida)) {
    salida <- salida[salida$clasificacion_oficial == filtros$clasificacion(), , drop = FALSE]
  }
  if (!identical(filtros$proyecto(), "__ALL__") && "proyecto_id" %in% names(salida)) {
    salida <- salida[salida$proyecto_id == filtros$proyecto(), , drop = FALSE]
  }
  if ("unidad_material" %in% names(salida)) salida$unidad_material <- homologar_unidad_material(salida$unidad_material)
  salida
}

construir_comparacion <- function(datos) {
  presupuesto <- aggregate(cantidad_referencia ~ proyecto_id + material_id + unidad_material,
                           datos$maestro_presupuesto, sum, na.rm = TRUE)
  names(presupuesto)[4] <- "presupuesto"
  precio_referencia <- unique(datos$maestro_presupuesto[c("proyecto_id", "material_id", "unidad_material", "precio_unitario_referencia")])
  clave_precio <- paste(precio_referencia$proyecto_id, precio_referencia$material_id,
                       precio_referencia$unidad_material, sep = "\034")
  # Presto conserva un único precio por proyecto, material y unidad en esta ejecución.
  # Si una fuente futura incluye precios distintos, no se asigna un precio ambiguo.
  precio_referencia$precio_unitario_referencia[duplicated(clave_precio) |
    duplicated(clave_precio, fromLast = TRUE)] <- NA_real_
  precio_referencia <- precio_referencia[!duplicated(clave_precio), , drop = FALSE]
  compras <- aggregate(cantidad_ordenada ~ escenario_id + proyecto_id + material_id + unidad_material,
                       datos$ordenes, sum, na.rm = TRUE)
  names(compras)[5] <- "compra"
  # Conservar grupos desconocidos: una suma parcial no es un total completo.
  consumo <- aggregate(cantidad_observada_proxy_periodo ~ escenario_id + proyecto_id + material_id + unidad_material,
                       datos$consumo, sum, na.action = na.pass)
  names(consumo)[5] <- "consumo_estimado"
  salida <- merge(compras, consumo,
                  by = c("escenario_id", "proyecto_id", "material_id", "unidad_material"), all = TRUE)
  salida <- merge(salida, presupuesto,
                  by = c("proyecto_id", "material_id", "unidad_material"), all.x = TRUE)
  salida <- merge(salida, precio_referencia,
                  by = c("proyecto_id", "material_id", "unidad_material"), all.x = TRUE)
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  salida <- merge(salida, catalogo, by = "proyecto_id", all.x = TRUE)
  descripcion <- unique(datos$maestro_presupuesto[c("material_id", "material_descripcion")])
  descripcion <- descripcion[!duplicated(descripcion$material_id), ]
  merge(salida, descripcion, by = "material_id", all.x = TRUE)
}

fecha_iso_dashboard <- function(x) {
  if (inherits(x, "Date")) return(x)
  texto <- as.character(x)
  unicas <- unique(texto)
  as.Date(unicas, format = "%Y-%m-%d")[match(texto, unicas)]
}

agregar_resumen_asof <- function(panel, eventos, claves, fecha_evento,
                                 acumuladas = character(), ultimas = character(),
                                 ventanas = list(), incluir_mismo_dia = FALSE,
                                 valores_sin_evento = list()) {
  # Alinea eventos con cada período usando solo información ocurrida hasta su corte.
  nombres_salida <- unique(c(names(acumuladas), names(ultimas), names(ventanas)))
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
      gsub("\r|\n", " ", valor)
    })
    do.call(paste, c(partes, sep = "\034"))
  }
  clave_panel <- crear_clave(panel, claves)
  clave_eventos <- crear_clave(eventos, claves)
  grupos_panel <- split(seq_len(nrow(panel)), clave_panel)
  grupos_eventos <- split(seq_len(nrow(eventos)), clave_eventos)
  fecha_panel_num <- as.numeric(fecha_iso_dashboard(panel$periodo))
  fecha_eventos <- fecha_iso_dashboard(eventos[[fecha_evento]])
  fecha_evento_num <- as.numeric(fecha_eventos)

  # Resolver las correspondencias de grupos una sola vez. Buscar cada nombre
  # dentro de la lista de eventos en cada iteración se vuelve muy costoso con
  # miles de grupos y no es necesario para conservar el mismo pareo.
  indices_eventos <- match(names(grupos_panel), names(grupos_eventos))
  # Acumular segmentos pequeños y escribir cada columna una sola vez; evita
  # copiar columnas completas del panel por cada grupo de material.
  filas_resultado <- vector("list", length(grupos_panel))
  resultados <- setNames(lapply(nombres_salida, function(x) vector("list", length(grupos_panel))), nombres_salida)
  for (i_grupo in seq_along(grupos_panel)) {
    filas_panel <- grupos_panel[[i_grupo]]
    i_eventos <- indices_eventos[i_grupo]
    if (is.na(i_eventos)) next
    filas_evento <- grupos_eventos[[i_eventos]]
    if (is.null(filas_evento) || !length(filas_evento)) next
    orden <- order(fecha_evento_num[filas_evento], filas_evento, na.last = NA)
    filas_evento <- filas_evento[orden]
    fechas <- fecha_evento_num[filas_evento]
    disponibles <- is.finite(fechas)
    filas_evento <- filas_evento[disponibles]
    fechas <- fechas[disponibles]
    if (!length(filas_evento)) next
    filas_resultado[[i_grupo]] <- filas_panel

    corte <- fecha_panel_num[filas_panel] - if (incluir_mismo_dia) 0 else 1e-7
    ultimo <- findInterval(corte, fechas)
    cums <- lapply(acumuladas, function(fuente) {
      valor <- suppressWarnings(as.numeric(eventos[[fuente]][filas_evento]))
      valor[!is.finite(valor)] <- 0
      cumsum(valor)
    })
    nombres_cum <- names(acumuladas)
    for (j in seq_along(nombres_cum)) {
      indice <- ultimo
      resultado <- numeric(length(indice))
      disponibles_indice <- indice > 0
      resultado[disponibles_indice] <- cums[[j]][indice[disponibles_indice]]
      resultados[[nombres_cum[j]]][[i_grupo]] <- resultado
    }
    for (nombre in names(ultimas)) {
      fuente <- unname(ultimas[[nombre]])
      valor <- eventos[[fuente]][filas_evento]
      indice_valido <- ultimo > 0
      resultado <- panel[[nombre]][filas_panel]
      if (any(indice_valido)) resultado[indice_valido] <- valor[ultimo[indice_valido]]
      resultados[[nombre]][[i_grupo]] <- resultado
    }
    for (nombre in names(ventanas)) {
      especificacion <- ventanas[[nombre]]
      fuente <- especificacion$fuente
      dias <- especificacion$dias
      valor <- suppressWarnings(as.numeric(eventos[[fuente]][filas_evento]))
      valor[!is.finite(valor)] <- 0
      # Se agrega un cero inicial para que el acumulado en el índice 0 también
      # tenga valor definido. Así, una ventana sin eventos previos no recorta
      # elementos al indexar y no provoca reciclaje de vectores.
      acumulado <- c(0, cumsum(valor))
      anterior <- findInterval(corte - dias, fechas)
      resultado <- acumulado[ultimo + 1L] - acumulado[anterior + 1L]
      resultados[[nombre]][[i_grupo]] <- resultado
    }
  }
  indices <- unlist(filas_resultado, use.names = FALSE)
  for (nombre in nombres_salida) {
    panel[[nombre]][indices] <- unlist(resultados[[nombre]], use.names = FALSE)
  }
  panel
}

construir_modelado <- function(datos) {
  consumo <- datos$consumo
  consumo$partida_id <- NULL
  consumo$tipologia_id <- NULL
  # Cantidad atribuida parcial y estado de captura no son predictores del consumo.
  consumo$cantidad_salida_atribuida_periodo <- NULL
  consumo$estado_atribucion <- NULL
  avance <- datos$avance_simulada
  # v4 distingue lunes del período y domingo de medición. Mantener compatibilidad.
  if (!"periodo" %in% names(avance)) names(avance)[names(avance) == "fecha_corte"] <- "periodo"
  claves <- c("escenario_id", "proyecto_id", "actividad_id", "periodo")
  campos_avance <- c(claves, "avance_programado_pct", "avance_observado_pct", "retraso_simulado_dias",
                     intersect("fecha_fin_observada", names(avance)))
  base <- merge(consumo, avance[campos_avance],
                by = claves, all.x = TRUE)

  presupuesto <- datos$maestro_presupuesto[c("proyecto_id", "actividad_id", "material_id", "unidad_material",
    "partida_id", "tipologia_id", "material_descripcion", "cantidad_referencia",
    "precio_unitario_referencia", "importe_referencia")]
  names(presupuesto)[names(presupuesto) == "partida_id"] <- "partida_maestro"
  names(presupuesto)[names(presupuesto) == "tipologia_id"] <- "tipologia_maestro"
  base <- merge(base, presupuesto,
                by = c("proyecto_id", "actividad_id", "material_id", "unidad_material"), all.x = TRUE)

  programacion <- datos$programacion[c("proyecto_id", "actividad_id", "partida_id", "tipologia_id",
    "actividad_nombre", "fecha_inicio_plan", "fecha_fin_plan", "duracion_plan_dias", "predecesoras", "peso_actividad")]
  names(programacion)[names(programacion) == "partida_id"] <- "partida_programacion"
  names(programacion)[names(programacion) == "tipologia_id"] <- "tipologia_programacion"
  base <- merge(base, programacion, by = c("proyecto_id", "actividad_id"), all.x = TRUE)
  elegir_valor <- function(principal, respaldo) {
    principal <- as.character(principal); respaldo <- as.character(respaldo)
    ifelse(is.na(principal) | !nzchar(trimws(principal)), respaldo, principal)
  }
  base$partida_id <- elegir_valor(base$partida_maestro, base$partida_programacion)
  base$tipologia_id <- elegir_valor(base$tipologia_maestro, base$tipologia_programacion)
  catalogo <- unique(datos$proyectos[c("proyecto_id", "nombre", "clasificacion_oficial")])
  base <- merge(base, catalogo, by = "proyecto_id", all.x = TRUE)
  base$periodo <- fecha_iso_dashboard(base$periodo)
  base$fecha_inicio_plan <- fecha_iso_dashboard(base$fecha_inicio_plan)
  base$fecha_fin_plan <- fecha_iso_dashboard(base$fecha_fin_plan)
  # Las compras se emiten antes del inicio planificado. Se conservan esas
  # semanas del consumo analítico y se asigna avance 0 solo antes del inicio;
  # el retraso simulado permanece ausente porque aún no se conoce en ese corte.
  antes_inicio <- !is.na(base$fecha_inicio_plan) & base$periodo < base$fecha_inicio_plan
  base$avance_programado_pct[antes_inicio & is.na(base$avance_programado_pct)] <- 0
  base$avance_observado_pct[antes_inicio & is.na(base$avance_observado_pct)] <- 0
  base$retraso_simulado_dias[antes_inicio] <- NA_real_
  if ("fecha_fin_observada" %in% names(avance)) {
    # Semanas de pendientes posteriores al cierre: conservar el último avance.
    fines <- unique(avance[c("escenario_id", "proyecto_id", "actividad_id", "fecha_fin_observada")])
    base$fecha_fin_observada <- NULL
    base <- merge(base, fines, by = c("escenario_id", "proyecto_id", "actividad_id"), all.x = TRUE)
    terminado <- !is.na(base$fecha_fin_observada) & base$periodo > fecha_iso_dashboard(base$fecha_fin_observada)
    base$avance_programado_pct[terminado & is.na(base$avance_programado_pct)] <- 100
    base$avance_observado_pct[terminado & is.na(base$avance_observado_pct)] <- 100
    base$fecha_fin_observada <- NULL  # resultado futuro; no entra al universo de predictores
  }
  # Códigos y categorías se modelan como factores, aunque la fuente los haya
  # almacenado como números; el código no tiene una distancia cuantitativa.
  for (variable in c("proyecto_id", "material_id", "actividad_id", "partida_id", "tipologia_id",
                     "clasificacion_oficial", "unidad_material")) {
    if (variable %in% names(base)) base[[variable]] <- factor(trimws(as.character(base[[variable]])))
  }
  base <- base[order(base$escenario_id, base$proyecto_id, base$actividad_id,
                     base$material_id, base$unidad_material, base$periodo), ]

  # Claves observadas: evitar construir el producto cartesiano de niveles.
  grupos <- do.call(paste, c(lapply(base[c("escenario_id", "proyecto_id", "actividad_id",
                                          "material_id", "unidad_material")], as.character), sep = "\034"))
  base$avance_incremental_pct <- ave(base$avance_observado_pct, grupos,
                                     FUN = function(x) pmax(0, c(x[1], diff(x))))
  totales <- ave(base$cantidad_presupuestada_periodo, grupos,
                 FUN = function(x) sum(x, na.rm = TRUE))
  base$consumo_pct_requerimiento <- ifelse(totales > 0,
    100 * base$cantidad_observada_proxy_periodo / totales, NA_real_)
  base$presupuesto_pct_periodo <- ifelse(totales > 0,
    100 * base$cantidad_presupuestada_periodo / totales, NA_real_)
  base$tiempo_serie_dias <- as.numeric(base$periodo - min(base$periodo, na.rm = TRUE))
  base$mes_periodo <- factor(format(base$periodo, "%m"), levels = sprintf("%02d", 1:12),
                             labels = c("Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"))
  base$dias_desde_inicio_actividad <- as.numeric(base$periodo - base$fecha_inicio_plan)
  base$dias_hasta_fin_plan <- as.numeric(base$fecha_fin_plan - base$periodo)
  texto_predecesoras <- as.character(base$predecesoras)
  texto_predecesoras[is.na(texto_predecesoras)] <- ""
  base$n_predecesoras <- vapply(strsplit(texto_predecesoras, "[;,|]+"),
    function(x) sum(nzchar(trimws(x))), integer(1))
  base$tiene_predecesora <- factor(ifelse(base$n_predecesoras > 0, "Sí", "No"), levels = c("No", "Sí"))

  # Órdenes: fecha, proveedor y precio solo se usan desde la fecha de orden.
  ordenes <- datos$ordenes
  ordenes$fecha_evento <- fecha_iso_dashboard(ordenes$fecha_orden)
  ordenes$evento_uno <- 1
  ordenes$plazo_comprometido_dias <- as.numeric(fecha_iso_dashboard(ordenes$fecha_comprometida) - ordenes$fecha_evento)
  ordenes$fecha_evento_num <- as.numeric(ordenes$fecha_evento)
  base <- agregar_resumen_asof(base, ordenes,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material", "actividad_id"), "fecha_evento",
    acumuladas = c(cantidad_ordenada_acumulada = "cantidad_ordenada", valor_orden_acumulado = "valor_orden",
                   ordenes_previas = "evento_uno", suma_plazo_comprometido = "plazo_comprometido_dias"),
    ultimas = c(precio_compra_ultimo = "precio_unitario_compra", proveedor_ultimo = "proveedor_id",
                fecha_ultima_orden_num = "fecha_evento_num"),
    incluir_mismo_dia = TRUE,
    valores_sin_evento = list(precio_compra_ultimo = 0, proveedor_ultimo = "Sin compra previa"))
  base$precio_compra_promedio_acumulado <- ifelse(base$cantidad_ordenada_acumulada > 0,
    base$valor_orden_acumulado / base$cantidad_ordenada_acumulada, 0)
  base$plazo_comprometido_promedio <- ifelse(base$ordenes_previas > 0,
    base$suma_plazo_comprometido / base$ordenes_previas, 0)
  base$dias_desde_ultima_orden <- ifelse(is.finite(base$fecha_ultima_orden_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultima_orden_num), 0)
  base$proveedor_ultimo <- factor(base$proveedor_ultimo)

  # Recepciones: se consideran solo las recibidas antes del período analizado.
  recepciones <- datos$recepciones
  recepciones$fecha_evento <- fecha_iso_dashboard(recepciones$fecha_recepcion)
  recepciones$evento_uno <- 1
  recepciones$entrega_parcial_uno <- as.numeric(tolower(as.character(recepciones$entrega_parcial)) %in% c("true", "1", "sí", "si"))
  recepciones$fecha_evento_num <- as.numeric(recepciones$fecha_evento)
  base <- agregar_resumen_asof(base, recepciones,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material"), "fecha_evento",
    acumuladas = c(cantidad_recibida_acumulada = "cantidad_recibida", suma_lead_time_previo = "lead_time_dias",
                   recepciones_previas = "evento_uno", entregas_parciales_previas = "entrega_parcial_uno"),
    ultimas = c(fecha_ultima_recepcion_num = "fecha_evento_num"),
    incluir_mismo_dia = FALSE)
  base$lead_time_promedio_previo <- ifelse(base$recepciones_previas > 0,
    base$suma_lead_time_previo / base$recepciones_previas, 0)
  base$proporcion_entregas_parciales_previas <- ifelse(base$recepciones_previas > 0,
    base$entregas_parciales_previas / base$recepciones_previas, 0)
  base$tiene_recepcion_previa <- factor(ifelse(base$recepciones_previas > 0, "Sí", "No"), levels = c("No", "Sí"))
  base$dias_desde_ultima_recepcion <- ifelse(is.finite(base$fecha_ultima_recepcion_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultima_recepcion_num), 0)

  # Bodega: saldos y movimientos estrictamente anteriores, nunca la salida del período respuesta.
  movimientos <- datos$movimientos
  movimientos$fecha_evento <- fecha_iso_dashboard(substr(as.character(movimientos$fecha_movimiento), 1, 10))
  movimientos$evento_uno <- 1
  proxy <- tolower(as.character(movimientos$es_consumo_proxy)) %in% c("true", "1", "sí", "si")
  movimientos$consumo_proxy_evento <- ifelse(proxy, as.numeric(movimientos$cantidad_movimiento), 0)
  movimientos$entrada_compra_evento <- ifelse(movimientos$tipo_movimiento == "entrada_compra", as.numeric(movimientos$cantidad_movimiento), 0)
  movimientos$cantidad_movimiento_num <- as.numeric(movimientos$cantidad_movimiento)
  movimientos$fecha_evento_num <- as.numeric(movimientos$fecha_evento)
  base <- agregar_resumen_asof(base, movimientos,
    c("escenario_id", "proyecto_id", "material_id", "unidad_material"), "fecha_evento",
    acumuladas = c(movimientos_previos = "evento_uno"),
    ultimas = c(saldo_stock_previo = "saldo_stock", tipo_movimiento_previo = "tipo_movimiento",
                bodega_ultima = "bodega_id", fecha_ultimo_movimiento_num = "fecha_evento_num"),
    ventanas = list(consumo_proxy_28d_previo = list(fuente = "consumo_proxy_evento", dias = 28),
                    entradas_bodega_28d_previas = list(fuente = "entrada_compra_evento", dias = 28),
                    cantidad_movimientos_28d = list(fuente = "cantidad_movimiento_num", dias = 28),
                    movimientos_28d = list(fuente = "evento_uno", dias = 28)),
    incluir_mismo_dia = FALSE,
    valores_sin_evento = list(saldo_stock_previo = 0, tipo_movimiento_previo = "Sin movimiento previo"))
  base$dias_desde_ultimo_movimiento <- ifelse(is.finite(base$fecha_ultimo_movimiento_num),
    pmax(0, as.numeric(base$periodo) - base$fecha_ultimo_movimiento_num), 0)
  base$tipo_movimiento_previo <- factor(base$tipo_movimiento_previo)
  base$bodega_ultima <- factor(base$bodega_ultima)
  base
}

etiquetas_predictoras <- c(
  avance_incremental_pct = "Avance incremental del período",
  avance_programado_pct = "Avance programado acumulado",
  avance_observado_pct = "Avance observado acumulado",
  retraso_simulado_dias = "Días de atraso de la actividad",
  presupuesto_pct_periodo = "Presupuesto asignado al período",
  cantidad_presupuestada_periodo = "Cantidad presupuestada en el período",
  cantidad_comprada_periodo = "Cantidad comprada en el período",
  precio_unitario_referencia = "Precio unitario presupuestado",
  importe_referencia = "Importe presupuestado del material y actividad",
  duracion_plan_dias = "Duración planificada de la actividad",
  peso_actividad = "Peso relativo de la actividad en la programación",
  tiene_predecesora = "La actividad tiene una actividad predecesora",
  n_predecesoras = "Número de actividades predecesoras",
  dias_desde_inicio_actividad = "Días desde el inicio planificado de la actividad",
  dias_hasta_fin_plan = "Días hasta el término planificado",
  tiempo_serie_dias = "Tiempo transcurrido desde el inicio de la serie",
  mes_periodo = "Mes del período",
  proyecto_id = "Proyecto (código como categoría)",
  clasificacion_oficial = "Clasificación oficial del proyecto",
  unidad_material = "Unidad de medida del material",
  material_id = "Material (código como categoría)",
  actividad_id = "Actividad (código como categoría)",
  partida_id = "Partida presupuestaria",
  tipologia_id = "Tipología del proyecto",
  cantidad_ordenada_acumulada = "Cantidad ordenada acumulada hasta el período",
  valor_orden_acumulado = "Valor de órdenes acumulado hasta el período",
  precio_compra_ultimo = "Precio de compra de la última orden conocida",
  precio_compra_promedio_acumulado = "Precio promedio ponderado de compra hasta el período",
  plazo_comprometido_promedio = "Plazo comprometido promedio de las órdenes conocidas",
  ordenes_previas = "Número de órdenes conocidas hasta el período",
  dias_desde_ultima_orden = "Días desde la última orden conocida",
  proveedor_ultimo = "Último proveedor conocido",
  cantidad_recibida_acumulada = "Cantidad recibida acumulada antes del período",
  lead_time_promedio_previo = "Plazo promedio de entrega en recepciones previas",
  proporcion_entregas_parciales_previas = "Proporción de recepciones parciales previas",
  recepciones_previas = "Número de recepciones previas",
  dias_desde_ultima_recepcion = "Días desde la última recepción previa",
  tiene_recepcion_previa = "Existe una recepción previa",
  saldo_stock_previo = "Stock disponible antes del período",
  consumo_proxy_28d_previo = "Consumo registrado en los 28 días previos",
  entradas_bodega_28d_previas = "Entradas de compra en los 28 días previos",
  cantidad_movimientos_28d = "Cantidad movida en bodega durante los 28 días previos",
  movimientos_28d = "Número de movimientos en los 28 días previos",
  movimientos_previos = "Número de movimientos previos acumulados",
  tipo_movimiento_previo = "Tipo del último movimiento previo",
  bodega_ultima = "Bodega del último movimiento previo",
  dias_desde_ultimo_movimiento = "Días desde el último movimiento previo"
)

fuentes_predictoras <- c(
  avance_incremental_pct="Avance de obra",avance_programado_pct="Avance de obra",avance_observado_pct="Avance de obra",retraso_simulado_dias="Avance de obra",
  presupuesto_pct_periodo="Consumo analítico / Presto",cantidad_presupuestada_periodo="Consumo analítico",cantidad_comprada_periodo="Órdenes resumidas por período",
  precio_unitario_referencia="Presto",importe_referencia="Presto",duracion_plan_dias="Programación de obra",peso_actividad="Programación de obra",
  tiene_predecesora="Programación de obra",n_predecesoras="Programación de obra",dias_desde_inicio_actividad="Programación de obra",dias_hasta_fin_plan="Programación de obra",
  tiempo_serie_dias="Calendario",mes_periodo="Calendario",proyecto_id="Maestro de proyectos",clasificacion_oficial="Maestro de proyectos",unidad_material="Presto / maestro de materiales",
  material_id="Presto / maestro de materiales",actividad_id="Programación de obra",partida_id="Presto / programación",tipologia_id="Presto / maestro de proyectos",
  cantidad_ordenada_acumulada="Órdenes de compra",valor_orden_acumulado="Órdenes de compra",precio_compra_ultimo="Órdenes de compra",
  precio_compra_promedio_acumulado="Órdenes de compra",plazo_comprometido_promedio="Órdenes de compra",ordenes_previas="Órdenes de compra",
  dias_desde_ultima_orden="Órdenes de compra",proveedor_ultimo="Órdenes de compra",cantidad_recibida_acumulada="Recepciones",
  lead_time_promedio_previo="Recepciones",proporcion_entregas_parciales_previas="Recepciones",recepciones_previas="Recepciones",
  dias_desde_ultima_recepcion="Recepciones",tiene_recepcion_previa="Recepciones",saldo_stock_previo="Movimientos de bodega",
  consumo_proxy_28d_previo="Movimientos de bodega, con rezago",entradas_bodega_28d_previas="Movimientos de bodega",
  cantidad_movimientos_28d="Movimientos de bodega",movimientos_28d="Movimientos de bodega",movimientos_previos="Movimientos de bodega",
  tipo_movimiento_previo="Movimientos de bodega",bodega_ultima="Movimientos de bodega",dias_desde_ultimo_movimiento="Movimientos de bodega"
)

evaluar_predictoras_eda <- function(entrenamiento, datos_futuros = list()) {
  respuesta <- entrenamiento$consumo_pct_requerimiento
  filas <- lapply(names(etiquetas_predictoras), function(variable) {
    if (!variable %in% names(entrenamiento)) {
      return(data.frame(
        variable_id = variable, Variable = unname(etiquetas_predictoras[variable]),
        Fuente = unname(fuentes_predictoras[variable]), Tipo = "No disponible", N_valido = 0L,
        Faltantes_pct = 100, Evidencia = "Columna no disponible en esta selección",
        Fuerza = NA_real_, Criterio = "No disponible",
        `Candidata para selección` = "No", Elegibilidad = "No disponible",
        Tratamiento_faltantes = "No disponible", check.names = FALSE
      ))
    }
    x <- entrenamiento[[variable]]
    categorica <- is.factor(x) || is.character(x) || is.logical(x)
    if (categorica) {
      x_original <- as.character(x)
      x_original[!is.na(x_original) & !nzchar(trimws(x_original))] <- NA_character_
      validos <- !is.na(x_original) & is.finite(respuesta)
      x <- x_original
      x[is.na(x)] <- "Dato no informado"
      niveles <- if (length(x)) nlevels(droplevels(factor(x[is.finite(respuesta)]))) else 0L
      fuerza <- NA_real_
      if (sum(validos) >= 20 && niveles >= 2 && any(validos)) {
        y <- respuesta[validos]
        grupo <- droplevels(factor(x[validos]))
        n_grupo <- table(grupo)
        media_grupo <- tapply(y, grupo, mean)
        suma_total <- sum((y - mean(y))^2)
        if (suma_total > 0) fuerza <- sum(as.numeric(n_grupo) * (media_grupo - mean(y))^2) / suma_total
      }
      evidencia <- if (is.finite(fuerza)) paste0("R² descriptivo entre categorías = ", formato_numero(fuerza, 3), "; ", niveles, " categorías") else paste0(niveles, " categorías; asociación no calculable")
      tipo <- "Categórica"
      varia <- niveles >= 2
      niveles_futuros <- unique(unlist(lapply(datos_futuros, function(d) {
        if (variable %in% names(d)) as.character(d[[variable]]) else character(0)
      }), use.names = FALSE))
      niveles_entrena <- unique(as.character(x[validos]))
      n_nuevos <- length(setdiff(niveles_futuros[!is.na(niveles_futuros)], niveles_entrena))
      faltantes_pct <- if (length(x_original)) 100 * mean(is.na(x_original) & is.finite(respuesta)) else 100
      tratamiento_faltantes <- if (faltantes_pct > 0) "Para el modelo: categoría 'Dato no informado'; el EDA conserva el vacío" else "Sin datos ausentes en la muestra del EDA"
    } else {
      x_original <- suppressWarnings(as.numeric(x))
      validos <- is.finite(x_original) & is.finite(respuesta)
      rho <- if (sum(validos) >= 20 && length(unique(x_original[validos])) >= 2)
        suppressWarnings(cor(x_original[validos], respuesta[validos], method = "spearman")) else NA_real_
      fuerza <- if (is.finite(rho)) abs(rho) else NA_real_
      evidencia <- if (is.finite(rho)) paste0("rho de Spearman = ", formato_numero(rho, 3)) else "Sin variación suficiente para resumir asociación"
      tipo <- "Cuantitativa"
      varia <- length(unique(x_original[validos])) >= 2
      n_nuevos <- 0L
      faltantes_pct <- if (length(x_original)) 100 * mean(!is.finite(x_original) & is.finite(respuesta)) else 100
      tratamiento_faltantes <- if (faltantes_pct > 0) "Para el modelo: mediana de la muestra de ajuste; el EDA conserva el vacío" else "Sin datos ausentes en la muestra del EDA"
    }
    elegible <- sum(validos) >= 20 && varia
    data.frame(
      variable_id = variable, Variable = unname(etiquetas_predictoras[variable]),
      Fuente = unname(fuentes_predictoras[variable]), Tipo = tipo, N_valido = sum(validos),
      Faltantes_pct = faltantes_pct, Evidencia = evidencia,
      Fuerza = fuerza,
      Criterio = "EDA descriptivo; sin corte univariado",
      `Candidata para selección` = if (elegible) "Sí" else "No",
      Elegibilidad = if (elegible && n_nuevos > 0) paste0("Candidata; ",n_nuevos," categorías no aparecen en la muestra inicial de revisión") else if (elegible) "Candidata" else if (sum(validos) < 20) "Menos de 20 observaciones válidas" else "Sin variación en la muestra del EDA",
      Tratamiento_faltantes = tratamiento_faltantes,
      check.names = FALSE
    )
  })
  do.call(rbind, filas)
}

evaluar_eda_temporal <- function(base) {
  necesarias <- c("consumo_pct_requerimiento", "periodo")
  if (is.null(base) || !nrow(base) || !all(necesarias %in% names(base))) return(NULL)
  base <- base[complete.cases(base[necesarias]) & is.finite(base$consumo_pct_requerimiento), , drop=FALSE]
  fechas <- sort(unique(as.Date(base$periodo)))
  if (nrow(base) < 20 || length(fechas) < 2) return(NULL)
  corte <- fechas[max(1L, floor(length(fechas) * .70))]
  entrenamiento <- base[as.Date(base$periodo) <= corte,,drop=FALSE]
  futuro <- base[as.Date(base$periodo) > corte,,drop=FALSE]
  if (nrow(entrenamiento) < 20) return(NULL)
  evaluar_predictoras_eda(entrenamiento, list(futuro))
}

preparar_predictoras_modelo <- function(entrenamiento, validacion, prueba, candidatas) {
  medianas <- list()
  categoricas <- character()
  conjuntos <- list(entrenamiento, validacion, prueba)
  for (variable in candidatas) {
    es_categorica <- is.factor(entrenamiento[[variable]]) || is.character(entrenamiento[[variable]]) || is.logical(entrenamiento[[variable]])
    if (es_categorica) {
      categoricas <- c(categoricas, variable)
      for (i in seq_along(conjuntos)) {
        valor <- as.character(conjuntos[[i]][[variable]])
        valor[!is.na(valor) & !nzchar(trimws(valor))] <- NA_character_
        valor[is.na(valor)] <- "Dato no informado"
        if (i == 1L) conjuntos[[i]][[variable]] <- factor(valor) else conjuntos[[i]][[variable]] <- valor
      }
    } else {
      valor_entrena <- suppressWarnings(as.numeric(conjuntos[[1]][[variable]]))
      valor_entrena[!is.finite(valor_entrena)] <- NA_real_
      mediana <- stats::median(valor_entrena, na.rm = TRUE)
      if (!is.finite(mediana)) mediana <- 0
      medianas[[variable]] <- mediana
      for (i in seq_along(conjuntos)) {
        valor <- suppressWarnings(as.numeric(conjuntos[[i]][[variable]]))
        valor[!is.finite(valor)] <- mediana
        conjuntos[[i]][[variable]] <- valor
      }
    }
  }
  list(entrenamiento = conjuntos[[1]], validacion = conjuntos[[2]], prueba = conjuntos[[3]],
       medianas = medianas, categoricas = categoricas)
}

texto_formula <- function(modelo_o_formula) {
  f <- if (inherits(modelo_o_formula, "lm")) formula(modelo_o_formula) else modelo_o_formula
  paste(deparse(f, width.cutoff = 500L), collapse = " ")
}

predecir_niveles_conocidos <- function(modelo, datos) {
  pred <- rep(NA_real_, nrow(datos))
  validos <- rep(TRUE, nrow(datos))
  nuevos <- datos
  if (length(modelo$xlevels)) {
    for (variable in names(modelo$xlevels)) {
      if (!variable %in% names(nuevos)) {
        validos[] <- FALSE
        next
      }
      valor <- as.character(nuevos[[variable]])
      niveles <- modelo$xlevels[[variable]]
      validos <- validos & !is.na(valor) & valor %in% niveles
      nuevos[[variable]] <- factor(valor, levels = niveles)
    }
  }
  if (any(validos)) {
    pred[validos] <- tryCatch(as.numeric(predict(modelo, newdata = nuevos[validos, , drop = FALSE])),
                              error = function(e) rep(NA_real_, sum(validos)))
  }
  list(prediccion = pred, filas_estimables = sum(is.finite(pred)), cobertura_pct = if (nrow(datos)) 100 * mean(is.finite(pred)) else 0)
}

evaluar_modelo_holdout <- function(modelo, datos, etapa, filas_comunes = NULL) {
  pred <- predecir_niveles_conocidos(modelo, datos)$prediccion
  validos <- is.finite(pred) & is.finite(datos$consumo_pct_requerimiento)
  if (!is.null(filas_comunes)) validos <- validos & filas_comunes
  if (!any(validos)) return(data.frame(Etapa = etapa, RMSE = Inf, MAE = Inf, N = 0, Cobertura_pct = 0))
  error <- datos$consumo_pct_requerimiento[validos] - pred[validos]
  data.frame(Etapa = etapa, RMSE = sqrt(mean(error^2)), MAE = mean(abs(error)), N = sum(validos),
             Cobertura_pct = 100 * sum(validos) / nrow(datos))
}

diagnosticar_supuestos <- function(modelo, datos_desarrollo) {
  p_texto <- function(p) if (!is.finite(p)) "No calculable" else if (p < .001) "p < 0,001" else paste0("p = ", formato_numero(p, 4))
  interpretar <- function(p, texto_rechazo, texto_no_rechazo) {
    if (!is.finite(p)) return("No fue posible interpretar la prueba con estos datos.")
    if (p < 0.05) paste0("Se rechaza H₀: ", texto_rechazo)
    else paste0("No se rechaza H₀: ", texto_no_rechazo, "; esto no demuestra que H₀ sea cierta.")
  }
  filas <- list()

  # RESET: revisa si potencias de los valores ajustados sugieren una forma no lineal.
  reset <- tryCatch({
    datos_aux <- modelo$model
    ajustados <- fitted(modelo)
    datos_aux$.ajustado2 <- ajustados^2
    datos_aux$.ajustado3 <- ajustados^3
    formula_base <- formula(modelo)
    modelo_base_aux <- lm(formula_base, data = datos_aux)
    modelo_reset <- lm(update(formula_base, . ~ . + .ajustado2 + .ajustado3), data = datos_aux)
    tabla <- anova(modelo_base_aux, modelo_reset)
    c(F = as.numeric(tabla$F[2]), p = as.numeric(tabla$`Pr(>F)`[2]))
  }, error = function(e) c(F = NA_real_, p = NA_real_))
  reset_p <- unname(reset["p"])
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Forma funcional (RESET; F parcial)",
    `Hipótesis nula / referencia` = "H₀: los términos adicionales de RESET no mejoran el modelo.",
    Resultado = paste0("F = ", formato_numero(reset["F"], 2), "; ", p_texto(reset_p)),
    Interpretación = interpretar(reset_p, "los términos añadidos aportan evidencia de una forma funcional incompleta; revisar no linealidad.", "esta prueba no detecta evidencia suficiente de términos omitidos."),
    check.names = FALSE
  )

  # Breusch–Pagan: contrasta si la varianza residual cambia con los predictores.
  bp <- tryCatch({
    X <- model.matrix(modelo)
    e2 <- residuals(modelo)^2
    ajuste_aux <- lm.fit(X, e2)
    tss <- sum((e2 - mean(e2))^2)
    rango <- max(1L, qr(X)$rank - 1L)
    r2 <- if (tss > 0) max(0, min(1, 1 - sum(ajuste_aux$residuals^2) / tss)) else NA_real_
    estadistico <- length(e2) * r2
    c(estadistico = estadistico, p = pchisq(estadistico, df = rango, lower.tail = FALSE))
  }, error = function(e) c(estadistico = NA_real_, p = NA_real_))
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Varianza constante (Breusch–Pagan)",
    `Hipótesis nula / referencia` = "H₀: la varianza de los errores es constante.",
    Resultado = if (is.finite(bp["estadistico"])) paste0("LM = ", formato_numero(bp["estadistico"], 2), "; ", p_texto(bp["p"])) else "No calculable",
    Interpretación = interpretar(bp["p"], "hay evidencia de varianza no constante; los errores estándar usuales pueden ser poco fiables.", "no se detecta evidencia suficiente contra la varianza constante."),
    check.names = FALSE
  )

  # Shapiro–Wilk se calcula con una muestra reproducible de hasta 5.000 residuos.
  normalidad_p <- tryCatch({
    residuos <- residuals(modelo)
    if (length(residuos) > 5000) {
      posiciones <- unique(round(seq(1, length(residuos), length.out = 5000)))
      residuos <- residuos[posiciones]
    }
    shapiro.test(residuos)$p.value
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Normalidad de residuos (Shapiro–Wilk)",
    `Hipótesis nula / referencia` = "H₀: los residuos siguen una distribución normal.",
    Resultado = p_texto(normalidad_p),
    Interpretación = interpretar(normalidad_p, "los residuos se apartan de la normalidad; revisar el gráfico Q–Q y considerar su efecto en la inferencia.", "no se detecta evidencia suficiente contra la normalidad; complementar con el gráfico Q–Q."),
    check.names = FALSE
  )

  # Correlación residual de orden 1 dentro de cada serie proyecto-material-actividad.
  autocor <- tryCatch({
    n <- min(nrow(datos_desarrollo), length(residuals(modelo)))
    d <- datos_desarrollo[seq_len(n), , drop = FALSE]
    d$.residuo <- residuals(modelo)[seq_len(n)]
    columnas_grupo <- intersect(c("proyecto_id", "material_id", "unidad_material", "actividad_id"), names(d))
    if (!length(columnas_grupo) || !"periodo" %in% names(d)) {
      NA_real_
    } else {
    grupo <- do.call(interaction, c(lapply(d[columnas_grupo], as.factor), list(drop = TRUE, lex.order = TRUE)))
      valores <- lapply(split(d, grupo), function(z) {
        z <- z[order(z$periodo), , drop = FALSE]
        if (nrow(z) < 3) return(NA_real_)
        suppressWarnings(cor(z$.residuo[-nrow(z)], z$.residuo[-1], use = "complete.obs"))
      })
      valores <- unlist(valores)
      valores <- valores[is.finite(valores)]
      if (length(valores)) median(abs(valores)) else NA_real_
    }
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Independencia temporal (correlación residual lag 1)",
    `Hipótesis nula / referencia` = "No se aplica una prueba formal; se resume la correlación entre semanas consecutivas.",
    Resultado = if (is.finite(autocor)) paste0("Mediana de |r| = ", formato_numero(autocor, 3)) else "No calculable en las series seleccionadas",
    Interpretación = if (is.finite(autocor) && autocor > 0.20) "La correlación supera el umbral descriptivo; revisar dependencia entre semanas. No es una decisión basada en un valor p." else "La correlación no supera el umbral descriptivo; esto no demuestra independencia temporal.",
    check.names = FALSE
  )

  # VIF se informa para predictores cuantitativos; los factores se revisan como bloques.
  vif <- tryCatch({
    terminos <- attr(terms(modelo), "term.labels")
    numericas <- terminos[vapply(terminos, function(v) v %in% names(modelo$model) && is.numeric(modelo$model[[v]]), logical(1))]
    if (length(numericas) < 2) {
      NA_real_
    } else {
      X <- as.matrix(modelo$model[numericas])
      valores <- vapply(seq_len(ncol(X)), function(j) {
        aux <- lm.fit(cbind(1, X[, -j, drop = FALSE]), X[, j])
        tss <- sum((X[, j] - mean(X[, j]))^2)
        r2 <- if (tss > 0) max(0, min(1, 1 - sum(aux$residuals^2) / tss)) else 1
        if (r2 >= 1) Inf else 1 / (1 - r2)
      }, numeric(1))
      max(valores, na.rm = TRUE)
    }
  }, error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Colinealidad (VIF, predictores cuantitativos)",
    `Hipótesis nula / referencia` = "No es una prueba de hipótesis; VIF > 5 es una señal orientativa de redundancia.",
    Resultado = if (is.infinite(vif)) "Máximo VIF = infinito" else if (is.finite(vif)) paste0("Máximo VIF = ", formato_numero(vif, 2)) else "No calculable con menos de dos predictores cuantitativos",
    Interpretación = if (is.infinite(vif) || (is.finite(vif) && vif > 5)) "El VIF supera la referencia; los coeficientes pueden ser inestables y difíciles de separar." else "El VIF no supera la referencia usada; no descarta toda colinealidad.",
    check.names = FALSE
  )

  # Cook se muestra como diagnóstico complementario; no implica eliminación automática.
  influencia <- tryCatch(sum(cooks.distance(modelo) > 4 / nobs(modelo), na.rm = TRUE),
                         error = function(e) NA_real_)
  filas[[length(filas) + 1]] <- data.frame(
    `Revisión` = "Observaciones influyentes (Cook)",
    `Hipótesis nula / referencia` = "No es una prueba de hipótesis; 4/n es una regla de cribado.",
    Resultado = if (is.finite(influencia)) paste0(influencia, " sobre umbral 4/n") else "No calculable",
    Interpretación = if (is.finite(influencia) && influencia > 0) "Hay observaciones que superan 4/n; inspeccionar su origen e influencia, sin eliminarlas automáticamente." else "No se detectaron observaciones sobre 4/n; la regla no prueba que todas tengan igual influencia.",
    check.names = FALSE
  )
  do.call(rbind, filas)
}

ajustar_regresion <- function(base) {
  predictores_fijos <- c("presupuesto_pct_periodo", "retraso_simulado_dias", "precio_compra_promedio_acumulado", "precio_unitario_referencia", "duracion_plan_dias")
  faltantes <- setdiff(c("consumo_pct_requerimiento", "periodo", predictores_fijos), names(base))
  if (length(faltantes)) return(list(ok = FALSE, mensaje = paste("Faltan columnas para el modelo:", paste(faltantes, collapse = ", "))))

  base$periodo <- as.Date(base$periodo)
  base <- base[complete.cases(base[c("consumo_pct_requerimiento", "periodo")]) & is.finite(base$consumo_pct_requerimiento) & base$consumo_pct_requerimiento >= 0, , drop = FALSE]
  if (nrow(base) < 120 || length(unique(base$actividad_id)) < 5 || !is.finite(sd(base$consumo_pct_requerimiento)) || sd(base$consumo_pct_requerimiento) == 0) {
    return(list(ok = FALSE, mensaje = paste0("La selección contiene ", nrow(base), " observaciones completas y ", length(unique(base$actividad_id)), " actividades. Se requieren al menos 120 observaciones, 5 actividades y variación en el consumo.")))
  }

  for (variable in predictores_fijos) {
    base[[variable]] <- suppressWarnings(as.numeric(as.character(base[[variable]])))
    base[[variable]][!is.finite(base[[variable]])] <- NA_real_
  }
  fechas <- sort(unique(base$periodo))
  if (length(fechas) < 10) return(list(ok = FALSE, mensaje = "Se necesitan al menos 10 períodos distintos para validación temporal."))
  corte_entrena <- fechas[max(1, floor(length(fechas) * .70))]
  corte_valida <- fechas[max(2, floor(length(fechas) * .85))]
  entrenamiento_original <- base[base$periodo <= corte_entrena, , drop = FALSE]
  validacion_original <- base[base$periodo > corte_entrena & base$periodo <= corte_valida, , drop = FALSE]
  prueba_original <- base[base$periodo > corte_valida, , drop = FALSE]
  if (nrow(entrenamiento_original) < 60 || nrow(validacion_original) < 20 || nrow(prueba_original) < 20) {
    return(list(ok = FALSE, mensaje = "La selección no permite formar conjuntos temporales suficientes de entrenamiento, validación y prueba."))
  }

  n_validos <- vapply(predictores_fijos, function(v) sum(is.finite(entrenamiento_original[[v]])), integer(1))
  pct_faltantes <- vapply(predictores_fijos, function(v) 100 * mean(!is.finite(entrenamiento_original[[v]])), numeric(1))
  sin_variacion <- predictores_fijos[vapply(predictores_fijos, function(v) {
    length(unique(entrenamiento_original[[v]][is.finite(entrenamiento_original[[v]])])) < 2L
  }, logical(1))]
  if (length(sin_variacion)) {
    return(list(ok = FALSE, mensaje = paste("No se puede estimar el modelo: predictor sin variación en entrenamiento:", paste(sin_variacion, collapse = ", "))))
  }
  preparados <- preparar_predictoras_modelo(entrenamiento_original, validacion_original, prueba_original, predictores_fijos)
  entrenamiento <- preparados$entrenamiento
  validacion <- preparados$validacion
  prueba <- preparados$prueba
  formula_modelo <- reformulate(predictores_fijos, response = "consumo_pct_requerimiento")

  modelo_entrenamiento <- lm(formula_modelo, data = entrenamiento)
  pred_validacion <- predecir_niveles_conocidos(modelo_entrenamiento, validacion)$prediccion
  validos_validacion <- is.finite(pred_validacion) & is.finite(validacion$consumo_pct_requerimiento)
  if (sum(validos_validacion) < 20) return(list(ok = FALSE, mensaje = "El modelo fijo permite evaluar menos de 20 observaciones en validación."))
  error_validacion <- validacion$consumo_pct_requerimiento[validos_validacion] - pred_validacion[validos_validacion]

  desarrollo <- entrenamiento
  validacion_desarrollo <- validacion
  for (variable in preparados$categoricas) {
    desarrollo[[variable]] <- as.character(desarrollo[[variable]])
    validacion_desarrollo[[variable]] <- as.character(validacion_desarrollo[[variable]])
  }
  desarrollo <- rbind(desarrollo, validacion_desarrollo)
  for (variable in preparados$categoricas) desarrollo[[variable]] <- factor(desarrollo[[variable]])
  modelo <- lm(formula_modelo, data = desarrollo)
  pred <- predecir_niveles_conocidos(modelo, prueba)$prediccion
  validos <- is.finite(pred) & is.finite(prueba$consumo_pct_requerimiento)
  if (sum(validos) < 20) return(list(ok = FALSE, mensaje = "El modelo fijo permite evaluar menos de 20 observaciones en la prueba temporal."))
  error <- prueba$consumo_pct_requerimiento[validos] - pred[validos]

  resumen <- summary(modelo)
  coeficientes <- as.data.frame(resumen$coefficients)
  coeficientes$termino <- rownames(coeficientes)
  rownames(coeficientes) <- NULL
  names(coeficientes)[1:4] <- c("estimacion", "error_estandar", "estadistico_t", "valor_p")
  seleccion <- data.frame(
    Fuente = unname(fuentes_predictoras[predictores_fijos]),
    Variable = unname(etiquetas_predictoras[predictores_fijos]),
    Tipo = "Cuantitativa",
    `N válido en entrenamiento` = unname(n_validos[predictores_fijos]),
    `Faltantes en entrenamiento (%)` = unname(pct_faltantes[predictores_fijos]),
    `Asociación descriptiva en EDA` = "Retenida en la selección Forward AIC previa",
    `Elegible para selección` = "Sí",
    `Seleccionada en el modelo final` = "Sí",
    Motivo = "Predictor seleccionado previamente; el dashboard no repite la búsqueda",
    check.names = FALSE
  )
  comparacion <- data.frame(
    Metodo = "Regresión lineal múltiple · cinco predictores preseleccionados",
    Formula = texto_formula(formula_modelo),
    R2 = resumen$r.squared,
    R2_ajustado = resumen$adj.r.squared,
    AIC = AIC(modelo),
    BIC = BIC(modelo),
    RMSE = sqrt(mean(error_validacion^2)),
    MAE = mean(abs(error_validacion)),
    N = sum(validos_validacion),
    Cobertura_pct = 100 * mean(validos_validacion),
    stringsAsFactors = FALSE
  )

  list(
    ok = TRUE, modelo = modelo, entrenamiento = entrenamiento,
    validacion = validacion, prueba = prueba[validos, ], prediccion = pred[validos],
    coeficientes = coeficientes, evaluacion_eda = NULL, seleccion = seleccion,
    comparacion_modelos = comparacion,
    diagnosticos_supuestos = diagnosticar_supuestos(modelo, desarrollo),
    metodo_final = "Regresión lineal múltiple con cinco predictores preseleccionados por Forward AIC",
    metricas = data.frame(
      Metrica = c("R² ajustado (desarrollo)", "RMSE (prueba temporal)", "MAE (prueba temporal)", "Observaciones de prueba", "Cobertura de prueba (%)"),
      Valor = c(resumen$adj.r.squared, sqrt(mean(error^2)), mean(abs(error)), sum(validos), 100 * mean(validos))
    ),
    formula = texto_formula(formula_modelo), corte_entrena = corte_entrena, corte_valida = corte_valida
  )
}

prueba_material <- function(tabla) {
  completa <- tabla[complete.cases(tabla[c("presupuesto", "compra", "consumo_estimado")]), , drop = FALSE]
  if (nrow(completa) < 3) return(list(ok = FALSE, mensaje = "Se requieren al menos tres proyectos comparables para aplicar la prueba relacionada."))
  matriz <- as.matrix(completa[c("presupuesto", "compra", "consumo_estimado")])
  if (!all(apply(matriz, 2, function(x) length(unique(x)) > 1))) {
    return(list(ok = FALSE, mensaje = "Una de las cantidades no varía entre proyectos; se muestra solo la comparación descriptiva."))
  }
  friedman <- tryCatch(friedman.test(matriz), error = function(e) NULL)
  pares <- list(c("Presupuesto", "Compra", 1, 2), c("Presupuesto", "Consumo estimado", 1, 3),
                c("Compra", "Consumo estimado", 2, 3))
  p <- vapply(pares, function(par) {
    primera <- matriz[, as.numeric(par[3])]
    segunda <- matriz[, as.numeric(par[4])]
    diferencias <- primera - segunda
    # Las sumas de períodos pueden dejar residuos de coma flotante aunque
    # las cantidades sean iguales. No convertirlos en una diferencia estadística.
    tolerancia <- 100 * .Machine$double.eps * pmax(1, abs(primera), abs(segunda))
    diferencias[abs(diferencias) <= tolerancia] <- 0
    if (!any(diferencias != 0)) return(NA_real_)
    tryCatch(wilcox.test(diferencias, mu = 0, exact = FALSE)$p.value,
             error = function(e) NA_real_)
  }, numeric(1))
  comparaciones <- data.frame(
    Comparacion = vapply(pares, function(x) paste(x[1], "vs.", x[2]), character(1)),
    `p sin ajustar` = p,
    `p ajustado (Holm)` = p.adjust(p, method = "holm"), check.names = FALSE)
  list(ok = !is.null(friedman), n = nrow(completa), friedman = friedman,
       comparaciones = comparaciones,
       mensaje = if (is.null(friedman)) "No fue posible calcular la prueba de Friedman." else "Prueba calculada correctamente.")
}

resumir_consumo_parcial_material <- function(tabla, consumo_crudo) {
  if (!nrow(tabla)) return(tabla)
  tabla$consumo_conocido <- NA_real_
  tabla$periodos_conocidos <- 0L
  tabla$periodos_registrados <- 0L
  tabla$periodos_incompletos <- ""
  z <- consumo_crudo[
    consumo_crudo$escenario_id == tabla$escenario_id[1] &
      consumo_crudo$material_id == tabla$material_id[1] &
      consumo_crudo$unidad_material == tabla$unidad_material[1], , drop = FALSE]
  for (i in seq_len(nrow(tabla))) {
    filas <- z[z$proyecto_id == tabla$proyecto_id[i], , drop = FALSE]
    if (!nrow(filas)) next
    conocidos <- is.finite(filas$cantidad_observada_proxy_periodo)
    tabla$consumo_conocido[i] <- sum(filas$cantidad_observada_proxy_periodo[conocidos])
    por_periodo <- split(conocidos, as.character(filas$periodo))
    completos <- vapply(por_periodo, all, logical(1))
    tabla$periodos_registrados[i] <- length(completos)
    tabla$periodos_conocidos[i] <- sum(completos)
    tabla$periodos_incompletos[i] <- paste(
      format(fecha_iso_dashboard(names(completos)[!completos]), "%d-%m-%Y"),
      collapse = ", ")
  }
  tabla
}

diccionario_real_dashboard <- function() {
  presto <- data.frame(
    base_id = "presto", Base = "Presto consolidado",
    variable_id = c("Tipo","Familia","Capitulo","Capitulos","Agrupacion","Cod. Partida","Partida","Codigo","Descripcion","Cantidad","Unidad","Precio Unit. ($)","Importe ($)","N Viv. (Factor)","Cantidad Total","Importe Total ($)","archivo_origen","subcarpeta"),
    Tipo = c(rep("Categórica",5),"Identificador","Texto","Identificador","Texto","Numérica","Categórica","Monetaria","Monetaria","Numérica","Numérica","Monetaria","Texto","Texto"),
    Unidad = c(rep("No aplica",9),"Unidad del recurso","No aplica","CLP por unidad","CLP","Viviendas por unidad presupuestaria","Unidad del recurso","CLP","No aplica","No aplica"),
    Definicion = c(
      "Tipo de fila presupuestaria; permite distinguir materiales de otros recursos.","Familia presupuestaria del recurso.","Código o nivel principal del capítulo de obra.","Nombre o descripción del capítulo y subcapítulo.","Agrupación o tipología informada en la fuente.","Código de partida de obra.","Nombre de la partida de obra.","Código empresarial del recurso o material.","Descripción empresarial del recurso.","Cantidad presupuestada en la fila original.","Unidad de medida informada por Presto.","Precio unitario presupuestario de referencia.","Importe presupuestario de la fila.","Factor interno de viviendas: un pareo completo cuenta como una unidad y cada departamento como una vivienda.","Cantidad escalada mediante el factor interno cuando corresponde.","Importe total presupuestario después del escalamiento.","Nombre del archivo empresarial de procedencia.","Carpeta original usada para conservar trazabilidad y clasificación."),
    Tratamiento = c("Se conserva y se usa para filtrar filas Material.",rep("Se conserva desde la fuente empresarial.",12),"Se completa mediante el criterio interno documentado; no es una variable simulada.","Se deriva de cantidad y factor cuando el archivo permite hacerlo.","Se deriva del importe y el factor cuando corresponde.","Se agrega durante la consolidación.","Se agrega durante la consolidación."),
    Oportunidad = c(
      "Usar un catálogo común de tipos para facilitar los filtros y las comparaciones.",
      "Homologar las familias presupuestarias entre proyectos.",
      "Unificar los códigos de capítulo utilizados en las obras.",
      "Normalizar los nombres de capítulos y subcapítulos.",
      "Acordar un catálogo compartido para las agrupaciones presupuestarias.",
      "Validar equivalencias de códigos de partida entre proyectos.",
      "Mantener un catálogo de nombres de partidas asociado a sus códigos.",
      "Construir una tabla de equivalencias para los códigos empresariales de materiales.",
      "Estandarizar descripciones para reconocer recursos equivalentes.",
      "Definir unidades de referencia comparables por recurso.",
      "Completar y homologar unidades para mejorar la cobertura de los análisis.",
      "Vincular el precio presupuestario con el precio de compra registrado.",
      "Relacionar el importe presupuestario con las órdenes efectivamente emitidas.",
      "Mantener documentado el criterio interno y sus factores para reproducir el cálculo.",
      "Dejar visible el cálculo aplicado al total de cantidades.",
      "Contrastar los importes presupuestados con el gasto ejecutado cuando se disponga de esa información.",
      "Aprovechar el archivo de origen para reforzar la trazabilidad.",
      "Relacionar la carpeta de procedencia con el catálogo oficial de proyectos."),
    stringsAsFactors = FALSE
  )
  batalla <- data.frame(
    base_id = "batalla", Base = "Sábana de materiales consolidada",
    variable_id = c("Recurso","Descripción","Unidad","Cantidad","Validación","Observación","archivo_origen","subcarpeta","hoja_origen"),
    Tipo = c("Identificador","Texto","Categórica","Numérica","Texto","Texto","Texto","Texto","Texto"),
    Unidad = c("No aplica","No aplica","No aplica","Unidad del recurso",rep("No aplica",5)),
    Definicion = c("Código del recurso o material.","Descripción del recurso.","Unidad de medida informada.","Cantidad informada en la sábana.","Campo reservado para el resultado de validación.","Campo reservado para observaciones de revisión.","Archivo empresarial de procedencia.","Carpeta original de procedencia.","Hoja de Excel de procedencia."),
    Tratamiento = c(rep("Se conserva desde la fuente empresarial.",6),rep("Se agrega durante la consolidación para asegurar trazabilidad.",3)),
    Oportunidad = c("Vincular los recursos con el código Presto mediante una tabla de equivalencias.",
      "Estandarizar las descripciones de materiales.",
      "Completar unidades compatibles para comparar cantidades.",
      "Relacionar las cantidades informadas con las órdenes y recepciones correspondientes.",
      "Aprovechar el campo para registrar resultados de validación.",
      "Usar el campo para documentar decisiones de revisión.",
      "Conservar el archivo de origen para trazabilidad.",
      "Vincular la subcarpeta con el catálogo de proyectos.",
      "Conservar la hoja de origen para facilitar la revisión."),
    stringsAsFactors = FALSE
  )
  rbind(presto, batalla)
}

fichas_simulacion_dashboard <- function() {
  data.frame(
    Base = c("Referencia presupuestaria Presto","Programación de obra","Avance de obra","Órdenes de compra","Recepciones","Movimientos de bodega","Consumo analítico"),
    Origen = c("Empresarial procesado con vínculo simulado","Simulado desde estructura Presto","Simulado por escenario","Simulado con ancla Presto","Simulado desde órdenes","Simulado por eventos conciliados","Derivado de las bases anteriores"),
    `Por qué se incorporó` = c(
      "Aporta los códigos, unidades, cantidades, precios e importes de referencia.","Representa la estructura temporal tipo carta Gantt descrita en las reuniones con la constructora.","Permite estudiar la relación entre avance y consumo.","Permite comparar presupuesto y compra y medir abastecimiento.","Distingue la compra de la recepción y permite calcular plazo de entrega y entregas parciales.","Permite reconstruir entradas, salidas, saldo y consumo estimado.","Unifica presupuesto, compra y salida trazable por material, actividad y período."),
    `Ancla empresarial` = c("Filas Material de Presto; se conservan cantidad, precio, importe, código y unidad.","Capítulo y subcapítulo Presto; peso por importe presupuestario.","Actividad y fechas de la programación simulada.","Cantidad y precio presupuestarios Presto; proyecto, actividad, material y unidad.","Orden simulada, cantidad ordenada y fechas de compromiso.","Recepciones, requerimiento presupuestario y proyecto/material.","Presupuesto Presto, órdenes, salidas elegibles y fechas comunes."),
    `Regla o distribución efectivamente utilizada` = c(
      "Agregación determinista por proyecto–actividad–material–unidad, conservando todos los materiales con código, unidad y cantidad válida.","Duración determinista: 10 + 30×raíz(importe actividad / importe máximo). Actividades secuenciales en días hábiles; inicio del portafolio 06-01-2025.","Retraso semanal = máximo(0, Normal(media del escenario, DE del escenario)); cortes semanales; avance planificado y observado lineales según tiempo transcurrido.","Plazo de entrega y retraso de recepción: uniforme discreta en los rangos del escenario. Precio: máximo(0,5; Normal(1, DE precio))×precio Presto. Cantidad: factor fijo del escenario×cantidad Presto. Proveedor: asignación determinista anónima.","Entrega parcial: Bernoulli con probabilidad del escenario. Si ocurre, se divide 60%/40%; si no, 100%. La fecha deriva de compromiso más retraso.","Stock inicial = proporción del escenario×requerimiento. Consumo total = factor del escenario×requerimiento. Distribución semanal mediante pesos seno; vínculo a actividad mediante Bernoulli de cobertura.","Agregación determinista por proyecto–material–actividad–período. El consumo estimado incluye solo salidas vinculadas; la cobertura es salida elegible / salida total."),
    `Parámetros numéricos` = c(
      "Sin límite de materiales por actividad.","Duración entre 10 y 40 días hábiles; desfase de inicio de 14 días entre proyectos.","Favorable N(0;0,5), base N(1;1), adverso N(3;1,5) semanas, truncadas en cero.","Plazo de entrega: 3–7, 5–14 y 10–28 días. Factor cantidad: 1,00; 1,05; 1,10. DE precio: 0,03; 0,08; 0,15.","Probabilidad parcial: 0,10; 0,25; 0,45. Retraso: −1–2; 0–5; 2–14 días.","Stock inicial: 0,10; 0,08; 0,05. Consumo total: 0,95; 0,95; 0,90. Cobertura: 0,95; 0,85; 0,70.","No agrega parámetros aleatorios propios; hereda los anteriores."),
    `Respaldo de la estructura` = c(
      "Archivos Presto de la empresa; Data Brief.","Carta Gantt mencionada por la empresa; Limbong et al.; Widhiawati et al.","Data Brief; información de avance prometida; Konior y Szóstak.","Órdenes prometidas por la empresa; Kar y Jha; Güths et al.","Órdenes y movimientos prometidos; Kar y Jha; Ren et al.","Movimientos prometidos; Ren et al.; Castillo Rodríguez et al.","Data Brief; Limbong et al.; Widhiawati et al.; Ren et al."),
    Oportunidad = c(
      "Enlazar capítulos y subcapítulos con los códigos operacionales de actividad.",
      "Contrastar la secuencia de actividades con la Carta Gantt de cada obra.",
      "Calibrar el avance con las mediciones periódicas de obra.",
      "Reemplazar los factores de sensibilidad por fechas y condiciones registradas.",
      "Ajustar la parcialidad y los plazos a los registros de recepción.",
      "Validar el vínculo entre las salidas de bodega y el uso de materiales en obra.",
      "Contrastar el consumo estimado con registros observados de utilización."),
    stringsAsFactors = FALSE, check.names = FALSE
  )
}

parametros_escenario_dashboard <- function() {
  path <- file.path("data","simulated","configuracion_ejecutada.json")
  if (!file.exists(path)) path <- file.path("config","simulacion","escenarios.json")
  config <- jsonlite::fromJSON(path, simplifyVector=FALSE)
  escenarios <- setNames(config$escenarios,vapply(config$escenarios,`[[`,character(1),"escenario_id"))
  numero <- function(v) formatC(v,format="f",digits=2,decimal.mark=",")
  valores <- function(z) c(numero(z$retraso_avance_medio_semanas),numero(z$retraso_avance_sd_semanas),
    paste(z$lead_time_min_dias,z$lead_time_max_dias,sep=" a "),
    paste(z$retraso_recepcion_min_dias,z$retraso_recepcion_max_dias,sep=" a "),
    numero(z$probabilidad_entrega_parcial),"Referencia Presto fija",numero(z$factor_cantidad_compra),
    numero(z$factor_consumo_total),numero(z$cobertura_consumo_proxy),numero(z$stock_inicial_proporcion))
  tabla <- data.frame(
    `Parámetro`=c("Retraso de avance: media configurada (semanas)","Retraso de avance: DE configurada (semanas)",
      "Plazo de entrega (días)","Desviación de recepción (días)","Probabilidad de entrega parcial",
      "Precio unitario de compra","Factor de cantidad comprada","Factor de consumo total",
      "Probabilidad de vincular la salida a una actividad","Proporción de stock inicial"),
    Favorable=valores(escenarios$favorable),Base=valores(escenarios$base),Adverso=valores(escenarios$adverso),
    Criterio=rep("Sensibilidad de diseño",10),check.names=FALSE)
  tabla$Criterio[6] <- "Referencia empresarial conservada"
  extra <- config$sensibilidad_adicional_consumo$factores
  if(length(extra)) tabla <- rbind(tabla,data.frame(
    `Parámetro`="Comprobación adicional del factor de consumo",Favorable="—",
    Base=paste(vapply(extra,numero,character(1)),collapse=" / "),Adverso="—",
    Criterio="Solo cambia consumo; conserva los eventos del escenario base",check.names=FALSE))
  tabla
}

# -----------------------------------------------------------------------------
# Pestaña 1: contexto y procedencia
# -----------------------------------------------------------------------------
antecedente_propuesta_ui <- function(numero, area, titulo, que_hicieron, donde_datos,
                                     metodo, resultados, aporte, referencia, url) {
  tags$details(
    class = "proposal-evidence-card",
    tags$summary(
      span(class = "proposal-evidence-number", numero),
      span(class = "proposal-evidence-heading",
           span(class = "proposal-evidence-area", area),
           strong(titulo)),
      span(class = "proposal-evidence-toggle", "Ver estudio")
    ),
    div(
      class = "proposal-evidence-body",
      div(class = "proposal-evidence-field", strong("¿Qué hicieron?"), p(que_hicieron)),
      div(class = "proposal-evidence-field", strong("¿Dónde y con qué datos?"), p(donde_datos)),
      div(class = "proposal-evidence-field", strong("¿Cómo lo hicieron?"), p(metodo)),
      div(class = "proposal-evidence-field", strong("¿Qué resultados obtuvieron?"), p(resultados)),
      div(class = "proposal-evidence-field proposal-evidence-contribution",
          strong("¿Cómo orienta este proyecto?"), p(aporte)),
      tags$a(class = "proposal-evidence-link", href = url, target = "_blank",
             rel = "noopener noreferrer", referencia)
    )
  )
}

contexto_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(
      class = "proposal-hero",
      span(class = "proposal-kicker", "Proyecto 03 · Problema general"),
      h2("De la orden de compra macro a la compra por avance de obra"),
      p("La propuesta busca mejorar la planificación del abastecimiento y reducir la exposición a faltantes y compras anticipadas. Su alcance completo requiere integrar decisiones estadísticas, operacionales y tecnológicas."),
      div(class = "proposal-decision",
          strong("Decisión que se desea apoyar"),
          span("¿Qué materiales conviene seguir comprando de forma macro y cuáles deberían abastecerse según el avance físico de la obra?"))
    ),
    div(class = "section-intro proposal-literature-intro",
        h2("¿Cómo se ha abordado este problema desde otras áreas?"),
        p("Cada estudio resuelve una parte de la problemática. Abre los bloques para conocer su contexto, datos, método, resultados y aporte a esta consultoría.")),
    div(
      class = "proposal-evidence-grid",
      antecedente_propuesta_ui(
        "01", "Logística de materiales", "Vincular entregas, actividades y costos",
        "Fang y Ng construyeron un modelo para organizar la logística de materiales y relacionar el programa de obra con las entregas.",
        "Analizaron la logística de una obra residencial de Hong Kong con uso intensivo de elementos prefabricados. Luego ilustraron el modelo con ocho actividades y sus consumos diarios de recursos.",
        "Asignaron costos a las actividades logísticas y aplicaron un algoritmo genético para elegir inicios de actividades y frecuencia de entregas, buscando reducir el costo logístico.",
        "En el ejemplo numérico, el costo mínimo fue de US$21.730 y el plan consideró entregas hasta el día 41. Es un resultado del caso ilustrativo, no una estimación para esta constructora.",
        "Muestra cómo conectar programación de obra, cantidades y entregas. No estima una asociación con consumo empresarial observado.",
        "Fang y Ng (2008) · texto completo en PDF",
        "https://www.irbnet.de/daten/iconda/CIB14635.pdf"
      ),
      antecedente_propuesta_ui(
        "02", "BIM y planificación digital", "Vincular materiales y actividades",
        "Kalantari, Taghaddos y Heydari desarrollaron un marco BIM para automatizar parcialmente la planificación de compras de materiales.",
        "Lo implementaron en un proyecto de construcción industrial. Extrajeron del modelo BIM cantidades, especificaciones y costos, e incorporaron restricciones financieras, almacenamiento, inflación y modalidades de pago.",
        "Conectaron información IFC con un motor de optimización y una representación BIM 4D para relacionar materiales, actividades y tiempo.",
        "El marco generó conjuntamente un programa de trabajo y un plan de órdenes de materiales bajo restricciones operacionales y financieras.",
        "Muestra cómo una programación detallada puede conectarse con requerimientos de materiales. Su aplicación exige información BIM estructurada que no forma parte de las bases actuales del proyecto.",
        "Kalantari, Taghaddos y Heydari (2024)",
        "https://doi.org/10.1016/j.autcon.2024.105803"
      ),
      antecedente_propuesta_ui(
        "03", "Estadística y pronóstico", "Anticipar necesidades de materiales",
        "Enríquez Zárate y Rodríguez Lozada compararon métodos de pronóstico para apoyar decisiones de compra e inventario.",
        "Trabajaron en una comercializadora de materiales de construcción de Tlaxcala, México. El análisis utilizó ventas históricas de cemento gris y 52 observaciones semanales para entrenar los modelos.",
        "Compararon regresión lineal y no lineal, suavización exponencial, redes neuronales, Box-Jenkins y prácticas simples utilizadas en el entorno empresarial.",
        "La regresión logarítmica presentó el mejor comportamiento y acertó en 88% de las ocasiones la dirección de la demanda.",
        "Respalda el uso de modelos estadísticos para anticipar necesidades y apoyar compras. Estudia ventas de una comercializadora, no consumo vinculado al avance físico de una obra.",
        "Enríquez Zárate y Rodríguez Lozada (2021)",
        "https://www.redalyc.org/journal/6379/637968303002/637968303002.pdf"
      )
    ),
    div(
      class = "literature-bridge",
      div(class = "literature-bridge-icon", "→"),
      div(
        strong("Del problema general al alcance estadístico"),
        p("La logística integra actividades, costos y entregas; BIM conecta materiales con actividades y la estadística permite estudiar o anticipar necesidades. Cada enfoque aborda una parte de la Propuesta 3. Esta presentación desarrolla las dos preguntas del Data Brief mediante un ejercicio con datos empresariales y simulados.")
      )
    ),
    div(class = "research-question-heading",
        span("Preguntas que guían esta presentación"),
        p("El EDA, las comparaciones y el modelo se organizan exclusivamente en torno a estas preguntas.")),
    div(class="brief-questions research-questions",
      div(class="brief-question brief-primary",
          span(class="question-label", "Pregunta estadística"),
          p("¿Qué variables disponibles presentan asociación con el consumo de materiales simulado en los proyectos analizados?"),
          tags$small("El EDA precede a la selección de variables; las asociaciones del modelo describen este ejercicio de simulación.")),
      div(class="brief-question brief-secondary",
          span(class="question-label", "Pregunta complementaria"),
          p("¿Existen diferencias entre las cantidades presupuestadas, compradas y consumidas en el ejercicio de simulación?"),
          tags$small("Las pruebas comparan planificación, adquisición y utilización dentro de los datos simulados; no estiman diferencias empresariales observadas."))),
    div(class = "scope-note",
        strong("Alcance de la entrega"),
        p("El trabajo presenta una aproximación estadística y metodológica. No implementa una solución integral de abastecimiento ni reemplaza la evaluación conjunta de planificación, adquisiciones, bodega, administración e informática.")),
    h3("Procedencia de la información"),
    div(class = "origin-definitions",
      div(class = "origin-definition origin-definition-real", span(class="origin-chip origin-real","Dato empresarial"), p("Información recibida o confirmada por la empresa; puede estar ordenada o integrada, pero no fue inventada.")),
      div(class = "origin-definition origin-definition-simulated", span(class="origin-chip origin-simulado","Dato simulado"), p("Información generada con reglas declaradas para demostrar el flujo estadístico y la trazabilidad.")),
      div(class = "origin-definition origin-definition-derived", span(class="origin-chip origin-derivado","Dato derivado"), p("Resultado calculado desde otras variables, como una razón, suma, promedio o indicador de cobertura."))),
    uiOutput(ns("resumen_fuentes")),
    div(class = "table-card", h3("Calidad de las bases empresariales disponibles"),
        p(class = "chart-note", "La tabla resume la calidad de los archivos recibidos. El detalle siguiente muestra los ajustes aplicados solo a una copia de análisis; los archivos fuente permanecen intactos."),
        tableOutput(ns("calidad_real")),
        h4("Tratamiento de valores faltantes"), tableOutput(ns("imputacion_real"))),
    tags$details(class="quality-details",tags$summary("Ver parámetros completos de los tres escenarios"),
      div(class="table-card",tableOutput(ns("parametros_escenarios")))),
    h2("Diccionarios de datos"),
    p(class="chart-note","Los diccionarios están separados para impedir que una variable empresarial se confunda con una variable simulada o derivada."),
    div(class="dictionary-zone dictionary-real",
      h3("Zona 1 · Variables entregadas por la empresa"),
      p("Incluye únicamente las columnas presentes en Presto consolidado y en la sábana de materiales consolidada."),
      selectInput(ns("base_real_id"),"Base empresarial",choices=c("Presto consolidado"="presto","Sábana de materiales"="batalla")),
      div(class="table-card",tableOutput(ns("tabla_diccionario_real")))),
    div(class="dictionary-zone dictionary-simulated",
      h3("Zona 2 · Variables simuladas y derivadas"),
      p("Incluye las variables de programación, avance, órdenes, recepciones, movimientos y consumo analítico, además de las anclas empresariales conservadas en esas bases."),
      selectInput(ns("base_variable_simulada"),"Base simulada o derivada",choices=c(
        "Referencia presupuestaria Presto"="maestro_presupuesto","Programación de obra"="programacion_obra",
        "Avance de obra"="avance_obra","Órdenes de compra"="ordenes_compra","Recepciones"="recepciones",
        "Movimientos de bodega"="movimientos_bodega","Consumo analítico"="consumo_analitico")),
      div(class="table-card",tableOutput(ns("tabla_diccionario_simulado"))))
  )
}

contexto_server <- function(id, datos) {
  moduleServer(id, function(input, output, session) {
    diccionario_real <- diccionario_real_dashboard()
    fichas_simulacion <- fichas_simulacion_dashboard()
    output$resumen_fuentes <- renderUI({
      presto_n <- if (is.null(datos$presto_real)) NA_integer_ else nrow(datos$presto_real)
      batalla_n <- if (is.null(datos$batalla_real)) NA_integer_ else nrow(datos$batalla_real)
      div(class = "kpi-grid",
          kpi_ui("Registros Presto consolidados", formato_numero(presto_n), "Información empresarial disponible"),
          kpi_ui("Registros sábana de materiales", formato_numero(batalla_n), "Información empresarial disponible"),
          kpi_ui("Bases operacionales simuladas", "5", "Avance, órdenes, recepciones, movimientos y consumo"))
    })
    output$calidad_real <- renderTable({
      evaluar <- function(nombre, tabla) {
        if (is.null(tabla)) return(data.frame(Base = nombre, Registros = "No disponible", `Variables informadas` = "—", `Campos totalmente vacíos` = "—", check.names = FALSE))
        celdas_vacias <- lapply(tabla, function(x) is.na(x) | trimws(as.character(x)) == "")
        columnas_vacias <- vapply(celdas_vacias, function(x) length(x) == 0L || all(x), logical(1))
        campos_informados <- tabla[, !columnas_vacias, drop = FALSE]
        data.frame(Base = nombre, Registros = nrow(tabla),
                   `Variables informadas` = ncol(campos_informados),
                   `Campos totalmente vacíos` = sum(columnas_vacias), check.names = FALSE)
      }
      rbind(evaluar("Presto consolidado", datos$presto_real_original), evaluar("Sábana consolidada", datos$batalla_real_original))
    }, striped = TRUE, bordered = FALSE, spacing = "s")
    output$imputacion_real <- renderTable({ datos$imputacion_real }, striped = TRUE, bordered = FALSE, spacing = "s")
    output$ficha_simulacion <- renderUI({
      fila <- fichas_simulacion[fichas_simulacion$Base == input$base_simulacion_ficha, , drop=FALSE]
      if(nrow(fila)!=1) return(div(class="catalog-base-card",p("Seleccione una base para ver su ficha.")))
      div(class="catalog-base-card",
        div(class="catalog-title-row",h3(fila$Base),span(class="origin-chip origin-simulado",fila$Origen)),
        div(class="catalog-facts",
          div(strong("Por qué fue necesaria"),p(fila[["Por qué se incorporó"]])),
          div(strong("Ancla empresarial utilizada"),p(fila[["Ancla empresarial"]])),
          div(strong("Distribución o regla efectiva"),p(fila[["Regla o distribución efectivamente utilizada"]])),
          div(strong("Valores utilizados para generar el escenario"),p(fila[["Parámetros numéricos"]])),
          div(strong("Respaldo de la estructura"),p(fila[["Respaldo de la estructura"]])),
          div(class="method-opportunity",strong("Oportunidad: "),fila$Oportunidad)))
    })
    output$parametros_escenarios <- renderTable({parametros_escenario_dashboard()},striped=TRUE,spacing="s")

    output$selector_variable_real <- renderUI({
      disponibles <- diccionario_real[diccionario_real$base_id == input$base_real_id,]
      if(!nrow(disponibles)) return(NULL)
      seleccionado <- input$variable_real_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      selectInput(session$ns("variable_real_id"),"Variable",
        choices=setNames(disponibles$variable_id,disponibles$variable_id),selected=seleccionado)
    })
    fila_variable_real <- reactive({
      disponibles <- diccionario_real[diccionario_real$base_id == input$base_real_id,]
      if(!nrow(disponibles)) return(disponibles)
      seleccionado <- input$variable_real_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      disponibles[disponibles$variable_id == seleccionado,,drop=FALSE]
    })
    output$ficha_variable_real <- renderUI({
      fila <- fila_variable_real()
      if(nrow(fila)!=1) return(div(class="catalog-variable-card",p("No hay variables disponibles para esta base.")))
      tabla <- if(input$base_real_id=="presto") datos$presto_real else datos$batalla_real
      vacios <- if(!is.null(tabla) && fila$variable_id %in% names(tabla)) sum(is.na(tabla[[fila$variable_id]]) | trimws(as.character(tabla[[fila$variable_id]]))=="") else NA_integer_
      porcentaje <- if(!is.null(tabla) && nrow(tabla)>0 && is.finite(vacios)) 100*vacios/nrow(tabla) else NA_real_
      div(class="catalog-variable-card",
        div(class="catalog-title-row",h3(fila$variable_id),span(class="variable-type-chip",fila$Tipo)),
        div(class="variable-detail-grid",
          div(strong("Definición"),p(fila$Definicion)),div(strong("Unidad"),p(fila$Unidad)),
          div(strong("Tratamiento aplicado"),p(fila$Tratamiento)),div(strong("Calidad observada"),p(if(is.finite(porcentaje)) paste0(vacios," valores vacíos (",formato_numero(porcentaje,2),"%)") else "No disponible")),
          div(class="method-opportunity",strong("Oportunidad: "),fila$Oportunidad)))
    })
    output$tabla_diccionario_real <- renderTable({
      x<-diccionario_real[diccionario_real$base_id==input$base_real_id,c("variable_id","Tipo","Unidad","Definicion","Tratamiento","Oportunidad")]
      names(x)<-c("Variable","Tipo","Unidad","Definición","Tratamiento","Oportunidad");x
    },striped=TRUE,spacing="s")

    output$selector_variable_simulada <- renderUI({
      disponibles <- datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,]
      if(!nrow(disponibles)) return(NULL)
      seleccionado <- input$variable_simulada_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      selectInput(session$ns("variable_simulada_id"),"Variable",
        choices=setNames(disponibles$variable_id,disponibles$variable_id),selected=seleccionado)
    })
    fila_variable_simulada <- reactive({
      disponibles <- datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,]
      if(!nrow(disponibles)) return(disponibles)
      seleccionado <- input$variable_simulada_id
      if(is.null(seleccionado) || !seleccionado %in% disponibles$variable_id) seleccionado <- disponibles$variable_id[1]
      disponibles[disponibles$variable_id==seleccionado,,drop=FALSE]
    })
    output$ficha_variable_simulada <- renderUI({
      fila<-fila_variable_simulada()
      if(nrow(fila)!=1) return(div(class="catalog-variable-card",p("No hay variables disponibles para esta base.")))
      clase<-if(grepl("real",fila$categoria_origen)) "real" else if(grepl("deriv",fila$categoria_origen)) "derivado" else "simulado"
      div(class="catalog-variable-card",
        div(class="catalog-title-row",h3(fila$variable_id),span(class=paste("origin-chip",paste0("origin-",clase)),fila$categoria_origen)),
        div(class="variable-detail-grid",
          div(strong("Definición"),p(fila$definicion)),div(strong("Tipo y unidad"),p(paste(fila$tipo,"·",fila$unidad))),
          div(strong("Cómo se generó o conservó"),p(fila$regla_generacion)),div(strong("Uso dentro del EDA"),p(fila$uso_eda)),
          div(strong("Respaldo"),p(fila$respaldo)),div(strong("Estado del parámetro"),p(fila$estado_parametro))))
    })
    output$tabla_diccionario_simulado <- renderTable({
      x<-datos$catalogo_variables[datos$catalogo_variables$base_id==input$base_variable_simulada,c("variable_id","tipo","unidad","categoria_origen","definicion","regla_generacion","respaldo","estado_parametro")]
      x$variable_id <- gsub("lead_time", "plazo_entrega", x$variable_id, fixed=TRUE)
      names(x)<-c("Variable","Tipo","Unidad","Origen","Definición","Regla efectiva","Respaldo","Estado del parámetro");x
    },striped=TRUE,spacing="s")
  })
}

# -----------------------------------------------------------------------------
# Pestaña 2: EDA y KPI
# -----------------------------------------------------------------------------
# Universo por proyecto de origen; conserva la clasificación oficial DS/Inmobiliaria.
filtrar_eda_por_vivienda <- function(tabla, tipo_vivienda) {
  if (is.null(tabla) || !nrow(tabla) || !"proyecto_id" %in% names(tabla)) return(tabla)
  ids <- if (identical(tipo_vivienda, "Casas")) sprintf("PRY-%03d", 3:9) else c("PRY-001", "PRY-002")
  tabla[as.character(tabla$proyecto_id) %in% ids, , drop=FALSE]
}

cobertura_eda <- function(x, comparacion) {
  y <- x$cantidad_observada_proxy_periodo
  positivos <- sum(is.finite(y) & y > 0)
  ceros <- sum(is.finite(y) & y == 0)
  desconocidos <- sum(!is.finite(y))
  total <- positivos + ceros + desconocidos
  list(positivos=positivos, ceros=ceros, desconocidos=desconocidos, total=total,
       atribucion_pct=if (positivos+desconocidos>0) 100*positivos/(positivos+desconocidos) else NA_real_,
       completos=sum(is.finite(comparacion$consumo_estimado)), combinaciones=nrow(comparacion))
}

mediana_porcentaje_eda <- function(cantidad,presupuesto) {
  validos <- is.finite(cantidad) & is.finite(presupuesto) & presupuesto>0
  if (!any(validos)) return("No disponible")
  paste0(formato_numero(median(100*cantidad[validos]/presupuesto[validos]),1),"%")
}

curva_avance_eda <- function(avance, programacion, proyectos) {
  a <- avance[avance$proyecto_id %in% proyectos,,drop=FALSE]
  s <- programacion[programacion$proyecto_id %in% proyectos,,drop=FALSE]
  if (!nrow(a) || !nrow(s)) return(data.frame())
  a$periodo <- fecha_iso_dashboard(if ("periodo" %in% names(a)) a$periodo else a$fecha_corte)
  semanas <- seq(min(a$periodo), max(a$periodo), by="week")
  proyectos_validos <- unique(as.character(s$proyecto_id))
  pp <- oo <- matrix(0, length(semanas), length(proyectos_validos))
  for (j in seq_along(proyectos_validos)) {
    ps <- s[s$proyecto_id == proyectos_validos[j],,drop=FALSE]
    pesos <- ps$peso_actividad
    pesos[!is.finite(pesos) | pesos<0] <- 0
    if (sum(pesos)==0) pesos[] <- 1
    pesos <- pesos/sum(pesos)
    for (i in seq_len(nrow(ps))) {
      z <- a[a$proyecto_id==ps$proyecto_id[i] & a$actividad_id==ps$actividad_id[i],,drop=FALSE]
      if (!nrow(z)) return(data.frame())
      z <- z[order(z$periodo),]
      indice <- findInterval(as.numeric(semanas), as.numeric(z$periodo))
      pp[,j] <- pp[,j] + c(0,z$avance_programado_pct)[indice+1L]*pesos[i]
      oo[,j] <- oo[,j] + c(0,z$avance_observado_pct)[indice+1L]*pesos[i]
    }
  }
  data.frame(periodo=semanas, avance_programado_pct=rowMeans(pp), avance_observado_pct=rowMeans(oo))
}

ranking_materiales_eda <- function(x, unidad) {
  x <- x[!is.na(x$unidad_material) & x$unidad_material==unidad,,drop=FALSE]
  if (!nrow(x)) return(data.frame())
  grupos <- split(seq_len(nrow(x)), as.character(x$material_id))
  filas <- lapply(grupos,function(i) {
    z <- x[i,,drop=FALSE]
    valido <- is.finite(z$consumo_estimado)
    if (!any(valido)) return(NULL)
    data.frame(material_id=as.character(z$material_id[1]),material_descripcion=z$material_descripcion[1],
      unidad_material=unidad,consumo_estimado=sum(z$consumo_estimado[valido]),
      proyectos_completos=length(unique(z$proyecto_id[valido])),proyectos_disponibles=length(unique(z$proyecto_id)))
  })
  salida <- do.call(rbind,filas)
  if (is.null(salida)) return(data.frame())
  head(salida[order(salida$consumo_estimado,decreasing=TRUE),,drop=FALSE],10)
}

dibujar_cobertura_eda <- function(cobertura) {
  cantidades <- c(cobertura$positivos,cobertura$ceros,cobertura$desconocidos)
  if (!sum(cantidades)) { plot.new(); text(.5,.5,"Sin registros en esta selección"); return(invisible(NULL)) }
  porcentajes <- 100*cantidades/sum(cantidades)
  colores <- c("#007866","#A8C800","#DC9637")
  par(mar=c(0.5,1,0.5,1))
  plot.new(); plot.window(xlim=c(0,100),ylim=c(0,1.5),xaxs="i",yaxs="i")
  extremos <- c(0,cumsum(porcentajes))
  rect(extremos[1:3],.65,extremos[2:4],1.35,col=colores,border=NA)
  centros <- cumsum(porcentajes)-porcentajes/2
  for (i in seq_along(centros)) if (porcentajes[i]>=6) text(centros[i],1,paste0(formato_numero(porcentajes[i],1),"%"),col=if(i==1)"white" else "#00453B",cex=1.12)
  legend(50,.2,xjust=.5,yjust=.5,legend=c("Positivo registrado","Cero registrado","Sin vínculo de actividad"),fill=colores,horiz=TRUE,bty="n",cex=1,xpd=NA)
}

dibujar_ranking_materiales_eda <- function(x, unidad) {
  etiquetas <- vapply(seq_len(nrow(x)),function(i) paste0(x$material_id[i]," [",x$proyectos_completos[i],"/",x$proyectos_disponibles[i]," proyectos]\n",
    paste(strwrap(x$material_descripcion[i],width=34),collapse="\n")),character(1))
  par(mar=c(5,20,2,5),cex.axis=1.1,cex.lab=1.1)
  posiciones <- seq_len(nrow(x)); valores <- rev(x$consumo_estimado)
  plot(valores,posiciones,type="n",xlim=c(0,max(valores)*1.22),ylim=c(.5,nrow(x)+.5),
       yaxt="n",ylab="",xlab=paste0("Consumo en proyectos con total completo (",unidad,")"))
  axis(2,at=posiciones,labels=rev(etiquetas),las=1,cex.axis=.9)
  segments(0,posiciones,valores,posiciones,col="#A8C800",lwd=2)
  points(valores,posiciones,pch=19,col="#007866",cex=1.1)
  text(valores,posiciones,labels=vapply(valores,function(v)formato_cantidad_eda(v),character(1)),pos=4,cex=1,xpd=NA)
}

dibujar_presupuesto_proyectos_eda <- function(agregado) {
  etiquetas <- vapply(seq_len(nrow(agregado)),function(i) paste(strwrap(paste0(agregado$nombre[i]," · ",agregado$clasificacion_oficial[i]),width=44),collapse="\n"),character(1))
  valores <- rev(agregado$importe_referencia/1e6)
  par(mar=c(5,19,2,6),cex.axis=1.1,cex.lab=1.1)
  yy <- barplot(valores,names.arg=rev(etiquetas),horiz=TRUE,las=1,
    col="#007866",border=NA,cex.names=.95,xlim=c(0,max(valores)*1.25),xlab="Presupuesto de materiales (millones de CLP)")
  text(valores,yy,labels=vapply(valores,function(v)formato_numero(v,1),character(1)),pos=4,xpd=NA,cex=1)
}

formato_cantidad_eda <- function(x) {
  if (!is.finite(x)) return("Sin total completo")
  if (x>0 && x<.1) return("<0,1")
  formato_numero(x,1)
}

variables_asociaciones_eda <- function(x) {
  catalogo <- c(consumo_pct_requerimiento="Consumo del período (%)",etiquetas_predictoras)
  disponibles <- intersect(names(catalogo),names(x))
  list(numericas=disponibles[vapply(x[disponibles],is.numeric,logical(1))],
       categoricas=disponibles[vapply(x[disponibles],function(v)is.factor(v)||is.character(v)||is.logical(v),logical(1))])
}

spearman_completo_eda <- function(datos,variables) {
  p <- length(variables)
  valores <- matrix(NA_real_,p,p,dimnames=list(variables,variables))
  npares <- niveles <- matrix(0L,p,p)
  if (!p) return(list(valores=valores,detalle=data.frame()))
  # Reutilizar rangos solo cuando coincide exactamente la máscara de pares.
  # Equivale a Spearman pairwise, sin muestrear ni imputar observaciones.
  mascaras <- list(); grupos <- list()
  for(i in seq_len(p)) {
    ok <- is.finite(datos[[variables[i]]])
    existentes <- which(vapply(mascaras,function(m)identical(m,ok),logical(1)))
    k <- if(length(existentes))existentes[1]else length(mascaras)+1L
    if(k>length(mascaras)) {mascaras[[k]] <- ok;grupos[[k]] <- integer()}
    grupos[[k]] <- c(grupos[[k]],i)
  }
  for(a in seq_along(grupos))for(b in a:length(grupos)) {
    ia <- grupos[[a]];ib <- grupos[[b]]
    ok <- mascaras[[a]] & mascaras[[b]]; n <- sum(ok)
    npares[ia,ib] <- npares[ib,ia] <- n
    ids <- unique(c(ia,ib))
    datos_par <- datos[ok,variables[ids],drop=FALSE]
    nr <- vapply(datos_par,function(v)length(unique(v)),integer(1))
    niveles[ia,ib] <- matrix(nr[match(ia,ids)],nrow=length(ia),ncol=length(ib))
    niveles[ib,ia] <- matrix(nr[match(ib,ids)],nrow=length(ib),ncol=length(ia))
    if(n<20) next
    rangos <- vapply(datos_par,rank,numeric(n),ties.method="average")
    if(is.null(dim(rangos))) rangos <- matrix(rangos,ncol=1)
    cr <- suppressWarnings(cor(rangos))
    cr[nr<2,] <- NA_real_; cr[,nr<2] <- NA_real_
    block <- cr[match(ia,ids),match(ib,ids),drop=FALSE]
    valores[ia,ib] <- block;valores[ib,ia] <- t(block)
  }
  detalle <- list()
  if(p>1)for(i in seq_len(p-1L))for(j in (i+1L):p) {
    estado <- if(npares[i,j]<20)"Menos de 20 pares" else if(min(niveles[i,j],niveles[j,i])<2)"Sin variación"else"Disponible"
    detalle[[length(detalle)+1L]] <- data.frame(variable_1=variables[i],variable_2=variables[j],
      pares=npares[i,j],asociacion=valores[i,j],niveles_1=niveles[i,j],niveles_2=niveles[j,i],
      esperadas_menor_5_pct=NA_real_,estado=estado)
  }
  list(valores=valores,detalle=if(length(detalle))do.call(rbind,detalle)else data.frame())
}

diccionario_asociaciones_eda <- function(variables,metodo) {
  catalogo <- c(consumo_pct_requerimiento="Consumo del período (%)",etiquetas_predictoras)
  data.frame(Código=sprintf(if(metodo=="spearman")"N%02d"else"C%02d",seq_along(variables)),
    Variable=unname(catalogo[variables]),Campo=variables,check.names=FALSE)
}

asociaciones_eda <- function(datos, variables, metodo=c("spearman","cramer")) {
  metodo <- match.arg(metodo)
  variables <- unique(variables[variables %in% names(datos)])
  valores <- matrix(NA_real_,length(variables),length(variables),dimnames=list(variables,variables))
  detalle <- list()
  if (metodo=="spearman") return(spearman_completo_eda(datos,variables))
  if (!length(variables)) return(list(valores=valores,detalle=data.frame()))
  for (i in seq_along(variables)) for (j in i:length(variables)) {
    x <- datos[[variables[i]]]; y <- datos[[variables[j]]]
    if (metodo=="spearman") {
      ok <- is.finite(x)&is.finite(y); x <- x[ok]; y <- y[ok]
    } else {
      x <- trimws(as.character(x)); y <- trimws(as.character(y))
      ok <- !is.na(x)&nzchar(x)&!is.na(y)&nzchar(y); x <- x[ok]; y <- y[ok]
    }
    n <- length(x); r <- length(unique(x)); c <- length(unique(y))
    v <- NA_real_; esperado_bajo <- NA_real_; estado <- "Disponible"
    if (n<20) estado <- "Menos de 20 pares"
    else if (r<2 || c<2) estado <- "Sin variación"
    else if (metodo=="spearman") v <- suppressWarnings(cor(x,y,method="spearman"))
    else if (as.double(r)*c>100000) estado <- "Tabla extensa; no calculable en esta vista"
    else {
      tab <- table(x,y)
      # Pearson sin corrección de continuidad: V descriptiva estándar.
      resultado <- suppressWarnings(chisq.test(tab,correct=FALSE))
      v <- sqrt(as.numeric(resultado$statistic)/(n*min(r-1,c-1)))
      v <- min(1,max(0,v))
      esperado_bajo <- 100*mean(resultado$expected<5)
    }
    valores[i,j] <- valores[j,i] <- v
    if (i<j) detalle[[length(detalle)+1L]] <- data.frame(variable_1=variables[i],variable_2=variables[j],
       pares=n,asociacion=v,niveles_1=r,niveles_2=c,esperadas_menor_5_pct=esperado_bajo,estado=estado)
  }
  list(valores=valores,detalle=if(length(detalle))do.call(rbind,detalle)else data.frame())
}

dibujar_asociaciones_eda <- function(resultado, metodo) {
  z <- resultado$valores
  if (ncol(z)<2) {plot.new();text(.5,.5,"Menos de dos variables disponibles en esta selección");return(invisible(NULL))}
  nombres <- colnames(z)
  etiquetas <- sprintf(if(metodo=="spearman")"N%02d"else"C%02d",seq_along(nombres))
  limites <- if(metodo=="spearman") c(-1,1) else c(0,1)
  paleta <- if(metodo=="spearman") colorRampPalette(c("#DC9637","#FFFFFF","#007866"))(101) else colorRampPalette(c("#F2F8F6","#007866"))(101)
  par(mar=c(4,4,4,2))
  n <- ncol(z)
  plot.new();plot.window(xlim=c(.5,n+.5),ylim=c(.5,n+.5),xaxs="i",yaxs="i")
  for(i in seq_len(n))for(j in seq_len(n)) {
    v <- z[i,j];k <- if(is.finite(v)) 1+round(100*(v-limites[1])/diff(limites)) else NA_integer_
    rect(j-.5,n-i+.5,j+.5,n-i+1.5,col=if(is.na(k))"#E8E8E8"else paleta[k],border="white")
    texto <- if(i==j)"—" else if(is.finite(v))formato_numero(v,2)else"ND"
    text(j,n-i+1,texto,cex=if(n>20).65 else .85,col=if(is.finite(v) && v>.6)"white"else"#00453B")
  }
  axis(1,at=seq_len(n),labels=etiquetas,las=2,tick=FALSE,cex.axis=.85)
  axis(2,at=seq_len(n),labels=rev(etiquetas),las=1,tick=FALSE,cex.axis=.85)
  title(main=if(metodo=="spearman")"rho de Spearman (−1 a 1)"else"V de Cramér (0 a 1)",cex.main=1)
}

eda_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "section-intro", h2("Análisis exploratorio e indicadores KPI"),
        p("Vista descriptiva que responde a los filtros generales. Las cantidades simuladas se identifican expresamente.")),
    tabsetPanel(id=ns("tipo_vivienda_eda"),selected="Casas",
      tabPanel("Casas",value="Casas"),tabPanel("Edificios",value="Edificios")),
    uiOutput(ns("kpis")),
    div(class="chart-card",h3("Cobertura del consumo registrado"),
      uiOutput(ns("cobertura_resumen")),plotOutput(ns("cobertura_grafico"),height="150px")),
    div(class = "model-grid", style="grid-template-columns:1fr;",
      div(class = "chart-card", h3("Compra y consumo respecto del presupuesto"), uiOutput(ns("alcance_comparacion")), plotOutput(ns("comparacion"), height = "340px")),
      div(class = "chart-card", h3("Avance programado y observado a través del tiempo"), div(class="conditional-note",strong("Curva simulada. "),
        "Se usa un perfil común por actividad con fechas y duraciones de diseño. Las curvas agregadas pueden diferir por programación, actividades y pesos. La literatura orienta el método; no determina la trayectoria de estas obras."),
        p(class="chart-note","Actividades ponderadas por presupuesto dentro de cada proyecto; promedio entre proyectos."),
        uiOutput(ns("version_curva")), plotOutput(ns("avance"), height = "360px"))),
    div(class = "model-grid", style="grid-template-columns:1fr;",
      div(class="chart-card", h3("Materiales con mayor consumo estimado"),
          p(class="chart-note","Solo proyectos con total completo; las etiquetas indican proyectos incluidos/disponibles por material."),
          selectInput(ns("unidad_material_top"), "Unidad", choices = NULL),
          uiOutput(ns("unidad_material_contexto")),
          plotOutput(ns("materiales_top"), height="560px"),
          tags$details(class="quality-details",tags$summary("Ver detalle por proyecto"),
            selectInput(ns("material_detalle"),"Material del gráfico",choices=NULL),
            p(class="chart-note","El valor en CLP usa el precio de referencia Presto y un total completo de consumo simulado; no representa gasto observado."),
            tableOutput(ns("proyectos_material")),
            uiOutput(ns("nota_proyectos_material")))),
      div(class="chart-card", h3("Presupuesto de materiales disponible por proyecto"),
          plotOutput(ns("presupuesto_proyectos"), height="420px"))),
    tags$details(class="quality-details",tags$summary("Asociaciones entre variables"),
      p(class="chart-note","Las matrices reúnen 47 variables explicativas y la respuesta de consumo simulado: 48 en total. Son asociaciones descriptivas de registros repetidos; ND significa que no se pudo calcular una asociación."),
      tabsetPanel(
        tabPanel("Cuantitativas · Spearman",
          uiOutput(ns("matriz_numericas_ui")),
          tags$details(tags$summary("Nombres de las variables numéricas"),tableOutput(ns("diccionario_numericas"))),
          tags$details(tags$summary("Ver pares válidos y valores"),tableOutput(ns("detalle_spearman")))),
        tabPanel("Categóricas · V de Cramér",
          p(class="chart-note","V estándar sin corrección de sesgo, entre categorías; la respuesta de consumo se mantiene cuantitativa."),
          uiOutput(ns("matriz_categoricas_ui")),
          tags$details(tags$summary("Nombres de las variables categóricas"),tableOutput(ns("diccionario_categoricas"))),
          tags$details(tags$summary("Ver tamaños y frecuencias esperadas"),tableOutput(ns("detalle_cramer"))),
          tags$a("Referencia del método",href="https://search.r-project.org/CRAN/refmans/DescTools/html/Assocs.html",target="_blank")))),
    h3("Evaluación exploratoria de 47 variables explicativas"),
        p(class="chart-note","La columna ‘Candidata’ señala variables con datos y variación suficientes para revisarse en el EDA. La elegibilidad temporal y la selección BIC se presentan en la pestaña 04."),
    uiOutput(ns("resumen_universo_predictoras")), uiOutput(ns("muestra_eda")),
    tags$details(class="quality-details",tags$summary("Ver el total de variables posibles para el modelamiento"),
      div(class="table-card", tableOutput(ns("tabla_predictoras_eda"))))
  )
}

eda_server <- function(id, datos, filtros, comparacion, modelado, evaluacion_eda_reactiva) {
  moduleServer(id, function(input, output, session) {
    tipo_vivienda <- reactive({
      if (identical(input$tipo_vivienda_eda,"Edificios")) "Edificios" else "Casas"
    })
    comp <- reactive(filtrar_eda_por_vivienda(filtrar_por_panel(comparacion,filtros,datos),tipo_vivienda()))
    mod <- reactive({
      base <- modelado()
      if (is.null(base)) return(modelo_vacio_dashboard())
      filtrar_eda_por_vivienda(filtrar_por_panel(base, filtros, datos),tipo_vivienda())
    })
    evaluacion_local <- reactive(evaluar_eda_temporal(mod()))
    cobertura <- reactive(cobertura_eda(mod(),comp()))
    output$cobertura_resumen <- renderUI({
      z <- cobertura()
      div(class="kpi-grid kpi-grid-four",
        kpi_ui("Positivos registrados",formato_numero(z$positivos)),
        kpi_ui("Registros con consumo cero",formato_numero(z$ceros)),
        kpi_ui("Sin vínculo de actividad",formato_numero(z$desconocidos)),
        kpi_ui("Atribución entre salidas",if(is.finite(z$atribucion_pct)) paste0(formato_numero(z$atribucion_pct,1),"%") else "No disponible"))
    })
    output$cobertura_grafico <- renderPlot(dibujar_cobertura_eda(cobertura()))
    output$alcance_comparacion <- renderUI({
      z <- cobertura()
      p(class="chart-note",paste0("Consumo: ",formato_numero(z$completos)," de ",formato_numero(z$combinaciones),
        " combinaciones proyecto–material–unidad con total completo."))
    })
    output$muestra_eda <- renderUI({
      x <- mod()
      p(class="chart-note",paste0("Base filtrada: ",formato_numero(nrow(x))," registros · Respuesta conocida: ",
        formato_numero(sum(is.finite(x$consumo_pct_requerimiento))),". La tabla corresponde a la muestra temporal inicial del EDA."))
    })
    output$kpis <- renderUI({
      x <- comp(); m <- mod()
      div(class = "kpi-grid kpi-grid-four",
          kpi_ui("Proyectos", formato_numero(length(unique(x$proyecto_id))), NULL),
          kpi_ui("Materiales", formato_numero(length(unique(x$material_id))), NULL),
          kpi_ui("Compra / presupuesto", mediana_porcentaje_eda(x$compra,x$presupuesto), NULL),
          kpi_ui("Consumo / presupuesto", mediana_porcentaje_eda(x$consumo_estimado,x$presupuesto), NULL))
    })
    output$comparacion <- renderPlot({
      x <- comp(); validate(need(nrow(x)>0, "No hay datos para esta selección."))
      x <- x[is.finite(x$presupuesto) & x$presupuesto>0,,drop=FALSE]
      compra_pct <- 100*x$compra/x$presupuesto
      consumo_pct <- 100*x$consumo_estimado/x$presupuesto
      valores <- c(100, median(compra_pct[is.finite(compra_pct)],na.rm=TRUE),
                   median(consumo_pct[is.finite(consumo_pct)],na.rm=TRUE))
      validate(need(any(is.finite(valores[-1])), "No hay cantidades suficientes para resumir esta selección."))
      etiquetas <- c("Presupuesto", "Compra mediana", "Consumo estimado mediano")
      limite <- max(125, ceiling(max(valores,na.rm=TRUE)/25)*25 + 25)
      par(mar=c(5,13,2,7), xaxs="i",cex.axis=1.1,cex.lab=1.1)
      posiciones <- barplot(valores, names.arg=etiquetas, col=c("#A8C800","#007866","#78BE20"),
        border=NA, xlim=c(0,limite), xlab="Porcentaje del presupuesto (%)", horiz=TRUE, las=1,
        cex.names=1.05, axes=FALSE)
      axis(1, at=seq(0,limite,by=25), labels=paste0(seq(0,limite,by=25), "%"))
      etiquetas_valor <- vapply(valores, function(v) if(is.finite(v)) paste0(formato_numero(v,1), "%") else "Sin total completo", character(1))
      text(ifelse(is.finite(valores),valores,0), posiciones, labels=etiquetas_valor, pos=4, cex=1.05, xpd=NA)
      abline(v=100,lty=2,col="#DC9637",lwd=2)
    })
    output$version_curva <- renderUI({
      versiones <- unique(as.character(mod()$ejecucion_id))
      versiones <- versiones[!is.na(versiones) & nzchar(versiones)]
      if(!length(versiones)) return(NULL)
      p(class="chart-note",strong("Versión de la simulación utilizada en este gráfico: "),
        paste(versiones,collapse=", "),
        ". SIM identifica la corrida de datos simulados; los números indican su fecha y versión.")
    })
    ranking <- reactive(ranking_materiales_eda(comp(),input$unidad_material_top))
    observe({
      x <- ranking()
      elecciones <- if(nrow(x))setNames(as.character(x$material_id),paste(x$material_id,x$material_descripcion,sep=" · "))else character()
      actual <- isolate(input$material_detalle)
      updateSelectInput(session,"material_detalle",choices=elecciones,
        selected=if(length(actual)&&actual %in% elecciones)actual else head(unname(elecciones),1))
    })
    output$proyectos_material <- renderTable({
      req(input$material_detalle,input$unidad_material_top)
      x <- comp();x <- x[x$material_id==input$material_detalle & x$unidad_material==input$unidad_material_top,,drop=FALSE]
      valor_clp <- x$consumo_estimado * x$precio_unitario_referencia
      data.frame(Proyecto=x$nombre,`Consumo estimado`=vapply(x$consumo_estimado,formato_cantidad_eda,character(1)),
        Unidad=x$unidad_material,
        `Valor estimado a precio Presto (CLP)`=vapply(valor_clp,function(v) if(is.finite(v)) paste0("$",formato_numero(v,0)) else "Sin total completo",character(1)),
        Estado=ifelse(is.finite(x$consumo_estimado),"Total completo","Atribución incompleta"),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$nota_proyectos_material <- renderUI({
      req(input$material_detalle,input$unidad_material_top)
      x <- comp(); x <- x[x$material_id==input$material_detalle & x$unidad_material==input$unidad_material_top,,drop=FALSE]
      incompletos <- unique(as.character(x$nombre[!is.finite(x$consumo_estimado)]))
      if(!length(incompletos)) return(NULL)
      div(class="conditional-note",strong("Atribución incompleta: "),
        paste0("En ",paste(incompletos,collapse=", ")," no se conoce un total de consumo para este ítem. Puede haber salidas parciales conocidas, pero no se sustituyen las cantidades no atribuidas por cero."))
    })
    variables_matrices <- reactive(variables_asociaciones_eda(mod()))
    numericas <- reactive(asociaciones_eda(mod(),variables_matrices()$numericas,"spearman"))
    categoricas <- reactive(asociaciones_eda(mod(),variables_matrices()$categoricas,"cramer"))
    contenedor_matriz <- function(id,variables) {
      lado <- max(650L,38L*length(variables)+120L)
      div(style="overflow:auto;max-height:820px;max-width:100%;",
          plotOutput(session$ns(id),width=paste0(lado,"px"),height=paste0(lado,"px")))
    }
    output$matriz_numericas_ui <- renderUI(contenedor_matriz("asociaciones_numericas",variables_matrices()$numericas))
    output$matriz_categoricas_ui <- renderUI(contenedor_matriz("asociaciones_categoricas",variables_matrices()$categoricas))
    output$diccionario_numericas <- renderTable(diccionario_asociaciones_eda(variables_matrices()$numericas,"spearman"),striped=TRUE,spacing="s")
    output$diccionario_categoricas <- renderTable(diccionario_asociaciones_eda(variables_matrices()$categoricas,"cramer"),striped=TRUE,spacing="s")
    output$asociaciones_numericas <- renderPlot(dibujar_asociaciones_eda(numericas(),"spearman"))
    output$asociaciones_categoricas <- renderPlot(dibujar_asociaciones_eda(categoricas(),"cramer"))
    output$detalle_spearman <- renderTable({
      x <- numericas()$detalle
      if(!nrow(x))return(NULL)
      x <- x[c("variable_1","variable_2","pares","asociacion","estado")]
      names(x) <- c("Variable 1","Variable 2","Pares válidos","rho de Spearman","Disponibilidad")
      x
    },digits=3,striped=TRUE,spacing="s")
    output$detalle_cramer <- renderTable({
      x <- categoricas()$detalle
      if(!nrow(x))return(NULL)
      names(x) <- c("Variable 1","Variable 2","Pares válidos","V de Cramér","Categorías 1","Categorías 2","Celdas esperadas <5 (%)","Disponibilidad")
      x
    },digits=3,striped=TRUE,spacing="s")
    output$avance <- renderPlot({
      ids <- unique(as.character(comp()$proyecto_id))
      avance <- datos$avance_simulada[datos$avance_simulada$escenario_id==filtros$escenario(),,drop=FALSE]
      curva <- curva_avance_eda(avance,datos$programacion,ids)
      validate(need(nrow(curva)>0,"No hay avance para esta selección."))
      par(cex.axis=1.1,cex.lab=1.1)
      matplot(curva$periodo,curva[c("avance_programado_pct","avance_observado_pct")],type="l",lwd=3,lty=c(2,1),
              col=c("#78BE20","#007866"),xlab="Período",ylab="Avance acumulado ponderado (%)",ylim=c(0,100))
      legend("topleft",legend=c("Programado","Observado"),col=c("#78BE20","#007866"),lty=c(2,1),lwd=3,bty="n",cex=1.05)
    })
    observe({
      unidades <- sort(unique(as.character(comp()$unidad_material)))
      unidades <- unidades[!is.na(unidades) & nzchar(unidades)]
      x <- comp()
      etiqueta_unidad <- function(u) {
        z <- x[x$unidad_material==u & is.finite(x$consumo_estimado) & x$consumo_estimado>0,,drop=FALSE]
        n <- length(unique(as.character(z$material_id)))
        nombre <- if(identical(u,"1")) "Código 1 (sin equivalencia confirmada)" else u
        paste0(nombre," · ",n," ",if(n==1) "material" else "materiales"," con total completo")
      }
      especiales <- c("1","CASA","Global","HR","MES","Día")
      generales <- setdiff(unidades,especiales)
      otras <- intersect(unidades,especiales)
      opciones <- list()
      if(length(generales)) opciones[["Unidades de cantidad"]] <- setNames(generales,vapply(generales,etiqueta_unidad,character(1)))
      if(length(otras)) opciones[["Ítems globales, servicios o códigos por revisar"]] <- setNames(otras,vapply(otras,etiqueta_unidad,character(1)))
      seleccion <- isolate(input$unidad_material_top)
      con_total <- generales[vapply(generales,function(u) any(x$unidad_material==u & is.finite(x$consumo_estimado) & x$consumo_estimado>0),logical(1))]
      predeterminada <- if("UN" %in% con_total) "UN" else if(length(con_total)) con_total[1] else if(length(unidades)) unidades[1] else character()
      updateSelectInput(session, "unidad_material_top", choices=opciones,
                        selected=if(length(unidades) && seleccion %in% unidades) seleccion else predeterminada)
    })
    output$unidad_material_contexto <- renderUI({
      u <- input$unidad_material_top
      req(u)
      x <- comp(); z <- x[x$unidad_material==u,,drop=FALSE]
      completos <- sum(is.finite(z$consumo_estimado) & z$consumo_estimado>0)
      explicacion <- switch(u,
        "1"="El código de unidad '1' figura en Presto sin equivalencia física confirmada.",
        "CASA"="CASA es la unidad presupuestaria del ítem; en Edificios aparece, por ejemplo, en ventanas de una sede social. No cuenta viviendas construidas.",
        "Global"="Global identifica un ítem presupuestario global, no una cantidad física comparable entre materiales.",
        "HR"="HR corresponde a horas en ítems como operador de grúa.",
        "MES"="MES corresponde a ítems presupuestados por mes.",
        "Día"="Día corresponde a ítems presupuestados por jornada.",
        "")
      aviso <- if(!completos) paste0("Hay ",nrow(z)," registros de proyecto–material–unidad, pero ninguno con consumo total completo y positivo para graficar.") else ""
      if(!nzchar(explicacion) && !nzchar(aviso)) return(NULL)
      p(class="chart-note",paste(explicacion,aviso))
    })
    output$materiales_top <- renderPlot({
      x <- comp(); unidad <- input$unidad_material_top
      validate(need(!is.null(unidad) && nzchar(unidad), "No hay unidades disponibles para esta selección."))
      x <- x[!is.na(x$unidad_material) & x$unidad_material==unidad,,drop=FALSE]
      validate(need(nrow(x)>0,"No hay materiales para esta unidad en los filtros actuales."))
      x <- ranking_materiales_eda(x,unidad)
      x <- x[is.finite(x$consumo_estimado) & x$consumo_estimado>0,,drop=FALSE]
      validate(need(nrow(x)>0,"No hay totales completos de consumo para esta unidad."))
      dibujar_ranking_materiales_eda(x,unidad)
    })
    output$presupuesto_proyectos <- renderPlot({
      x <- filtrar_eda_por_vivienda(datos$maestro_presupuesto,tipo_vivienda())
      catalogo <- unique(datos$proyectos[c("proyecto_id","nombre","clasificacion_oficial")])
      x <- merge(x,catalogo,by="proyecto_id",all.x=TRUE)
      if (!identical(filtros$clasificacion(),"Todas")) x <- x[x$clasificacion_oficial==filtros$clasificacion(),,drop=FALSE]
      if (!identical(filtros$proyecto(),"__ALL__")) x <- x[x$proyecto_id==filtros$proyecto(),,drop=FALSE]
      x <- x[is.finite(x$importe_referencia) & x$importe_referencia>0,,drop=FALSE]
      validate(need(nrow(x)>0,"No hay presupuesto de materiales para esta selección."))
      agregado <- aggregate(importe_referencia ~ proyecto_id + nombre + clasificacion_oficial, x, sum, na.rm=TRUE)
      agregado <- agregado[order(agregado$importe_referencia,decreasing=TRUE),,drop=FALSE]
      agregado <- head(agregado,10); validate(need(nrow(agregado)>0,"No hay proyectos con presupuesto en esta selección."))
      dibujar_presupuesto_proyectos_eda(agregado)
    })
    output$resumen_universo_predictoras <- renderUI({
      tabla<-evaluacion_local()
      validate(need(!is.null(tabla),"No hay observaciones suficientes para caracterizar las variables."))
      n_total<-nrow(tabla); n_elegibles<-sum(tabla[["Candidata para selección"]]=="Sí")
      div(class="eda-category-card",strong(paste0(n_elegibles," de ",n_total," variables explicativas tienen información suficiente para el EDA")),
        p("Se pide un mínimo de 20 observaciones válidas y variación. Este resultado permite describir asociaciones; la revisión temporal y los motivos de exclusión se muestran en la pestaña 04."))
    })
    output$clasificacion_eda <- renderUI({
      tabla<-evaluacion_local()
      validate(need(!is.null(tabla),"No existe información suficiente."))
      fila<-tabla[tabla$Tipo=="Categórica",,drop=FALSE]
      if(!nrow(fila)) return(NULL)
      div(class="eda-category-card",strong("Variables categóricas"),
          p(paste0(nrow(fila)," variables revisadas; ",sum(fila[["Candidata para selección"]]=="Sí")," elegibles para selección. La asociación y los faltantes de cada una aparecen en la tabla completa.")))
    })
    output$tabla_predictoras_eda <- renderTable({
      tabla<-evaluacion_local(); validate(need(!is.null(tabla),"No existe información suficiente."))
      x <- tabla[c("Fuente","Variable","Tipo","N_valido","Faltantes_pct","Evidencia","Candidata para selección","Elegibilidad","Tratamiento_faltantes")]
      names(x) <- c("Fuente", "Variable", "Tipo", "Pares válidos en muestra EDA", "Ausencia del predictor con respuesta conocida (%)", "Asociación descriptiva", "Candidata para selección", "Motivo", "Tratamiento para el modelo")
      x
    },striped=TRUE,spacing="s")
  })
}

# -----------------------------------------------------------------------------
# Pestaña 3: etapas y metodología
# -----------------------------------------------------------------------------
metodologia_final_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class="section-intro",h2("Etapas del proyecto y metodologías estadísticas"),p("Alcance comprometido y decisiones metodológicas defendibles.")),
    div(class="model-detail-grid",
      tags$details(class="model-detail-card",open=TRUE,
        tags$summary(span(class="model-stage","Etapa 01"),span(class="model-title","Integración, EDA y caracterización"),span(class="model-status status-candidate","Desarrollada")),
        div(class="model-detail-body",
          div(class="model-field",strong("Objetivo"),p("Integrar Presto y sábana de materiales; describir calidad, presupuesto y estructura de proyectos.")),
          div(class="model-field",strong("Métodos"),p("Depuración reproducible, frecuencias, distribuciones, razones e indicadores descriptivos.")),
          div(class="model-field",strong("Resultado"),p("Diagnóstico de las fuentes reales y demostración visual de las bases operacionales simuladas.")),
          div(class="method-opportunity",strong("Oportunidad: "),"registrar de forma integrada las variables operacionales permitirá aplicar el flujo a la gestión periódica."))),
      tags$details(class="model-detail-card",
        tags$summary(span(class="model-stage","Etapa 02"),span(class="model-title","Comparación de cantidades relacionadas"),span(class="model-status status-candidate","Implementada con simulación")),
        div(class="model-detail-body",
          div(class="model-field",strong("Unidad de análisis"),p("Proyecto–material–unidad, con presupuesto, compra y consumo estimado relacionados.")),
          div(class="model-field",strong("Prueba general"),p("Friedman, porque compara tres mediciones relacionadas sin exigir normalidad.")),
          div(class="model-field",strong("Comparaciones posteriores"),p("Wilcoxon pareado y corrección de Holm para controlar comparaciones múltiples.")),
          div(class="model-field",strong("Condición"),p("Se requieren al menos tres proyectos comparables y variación en las tres cantidades.")),
          div(class="model-references",strong("Respaldo metodológico: "),"pruebas no paramétricas para medidas relacionadas y corrección de Holm; la selección final se recalibrará con los registros operacionales."))),
      tags$details(class="model-detail-card",
        tags$summary(span(class="model-stage","Etapa 03"),span(class="model-title","Regresión lineal múltiple + MRP inicial")),
        div(class="model-detail-body",
          div(class="model-field",strong("Regresión lineal múltiple"),p("Sirve como referencia para estudiar asociaciones ajustadas con el consumo simulado. La selección BIC reduce coeficientes, pero los diagnósticos impiden atribuir efectos empresariales a sus betas.")),
          div(class="model-field",strong("MRP inicial"),p("Ordena el requerimiento bruto de cada material por período, según el presupuesto y la programación, para mostrar cuándo y cuánto se requiere.")),
          div(class="model-references",tags$ul(
            tags$li(tags$a(href="https://ascelibrary.com/doi/10.1061/%28ASCE%29CO.1943-7862.0001998",target="_blank","Kar y Jha (2021): regresión en abastecimiento de construcción.")),
            tags$li(tags$a(href="https://ojs.unud.ac.id/index.php/jits/article/view/71128",target="_blank","Widhiawati et al.: planificación de requerimientos de materiales."))))))
  ))
}

metodologia_final_server <- function(id) moduleServer(id, function(input, output, session) {})

# -----------------------------------------------------------------------------
# Pestaña 4: preparación, diagnóstico y validación
# -----------------------------------------------------------------------------
diagnostico_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class="section-intro",h2("Preparación, diagnóstico y validación"),p("Pruebas e indicadores para evaluar el ajuste y sus errores.")),
    tabsetPanel(id=ns("etapa_diagnostico"),selected="Etapa 02 · Comparaciones",
      tabPanel("Etapa 02 · Comparaciones",
        uiOutput(ns("suficiencia_comparacion")),
        div(class="table-card",h3("Preparación de la comparación"),tableOutput(ns("diag_comparacion")))),
      tabPanel("Etapa 03 · Regresión",
        p(class="chart-note","Diagnósticos del modelo seleccionado con BIC sobre la muestra de ajuste. Los filtros de proyecto no recalculan estas pruebas."),
        uiOutput(ns("suficiencia_modelo")),
        div(class="table-card",h3("De las variables exploradas a las candidatas del modelo"),
          p(class="chart-note","Primero se revisó cada variable del EDA según cuándo se conoce, si contiene información de la respuesta y si repite otra variable. Después se aplicó BIC a los términos candidatos."),
          div(class="model-grid",style="grid-template-columns:repeat(3,minmax(180px,1fr));",
            div(class="model-card",strong("47 variables"),p("Explicativas revisadas en el EDA")),
            div(class="model-card",strong("22 + 1 + 5"),p("22 directas, 1 transformada y 5 reconstruidas con información previa")),
            div(class="model-card",strong("28 términos"),p("Universo candidato antes de la selección BIC"))),
          p(class="chart-note","El conteo de 28 incluye versiones reconstruidas de algunas variables; por eso no es una simple resta de 47 menos las excluidas. El proveedor se reconstruyó para trazabilidad, pero no entró en este universo principal."),
          tags$details(class="quality-details",tags$summary("Ver decisión y motivo de cada una de las 47 variables"),
            div(style="overflow-x:auto;padding:14px;",tableOutput(ns("auditoria_variables"))))),
        div(class="table-card",h3("Diagnóstico del ajuste y revisión de supuestos"),
          p(class="chart-note","La tabla diferencia pruebas de hipótesis de indicadores descriptivos y explica cómo leer cada resultado."),
          tableOutput(ns("diag_supuestos"))),
        div(class="model-grid",
          div(class="chart-card",h3("Residuos frente a valores ajustados"),plotOutput(ns("residuos"),height="310px")),
          div(class="chart-card",h3("Gráfico Q–Q de residuos"),plotOutput(ns("qq"),height="310px"))),
        tags$details(class="quality-details",tags$summary("Ver preparación de la regresión"),
          div(class="table-card",h3("Etapa 03 · Preparación de la regresión"),tableOutput(ns("diag_regresion"))))))
  )
}

diagnostico_server <- function(id, datos, filtros, comparacion, modelado, modelo_reactivo, evaluacion_eda_reactiva) {
  moduleServer(id, function(input, output, session) {
    diagnostico_actual <- reactive({
      ruta <- file.path("outputs/modelado_v4/diagnosticos_bic_anticipatorios_v4",paste0(filtros$escenario(),".rds"))
      if(!file.exists(ruta)) return(NULL)
      readRDS(ruta)
    })
    seleccion_actual <- reactive({
      ruta <- file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4",paste0(filtros$escenario(),".rds"))
      if(!file.exists(ruta)) return(NULL)
      x <- readRDS(ruta)
      x$modelos[[x$metodo_referencia_validacion]]
    })
    residuos_actuales <- reactive({
      ruta <- file.path("outputs/modelado_v4/diagnosticos_bic_anticipatorios_v4",paste0("grafico_residuos_",filtros$escenario(),".rds"))
      if(!file.exists(ruta)) return(NULL)
      readRDS(ruta)
    })
    comp <- reactive(filtrar_por_panel(comparacion,filtros,datos)); mod <- reactive({
      base <- modelado()
      if (is.null(base)) return(modelo_vacio_dashboard())
      filtrar_por_panel(base,filtros,datos)
    })
    output$suficiencia_comparacion <- renderUI({
      x<-comp()
      div(class="kpi-grid",
        kpi_ui("Observaciones con las tres cantidades",formato_numero(sum(complete.cases(x[c("presupuesto","compra","consumo_estimado")]))),"Proyecto–material–unidad"))
    })
    output$suficiencia_modelo <- renderUI({
      ajuste<-seleccion_actual()
      div(class="kpi-grid",
        kpi_ui("Términos retenidos",if(!is.null(ajuste)) formato_numero(length(ajuste$terminos)) else "—",
          if(!is.null(ajuste)) sub("AIC","BIC",etiqueta_metodo_modelo_v4(ajuste$metodo)) else "Resultado no disponible"),
        kpi_ui("Regresión seleccionada con BIC",if(!is.null(ajuste)) "Disponible" else "No disponible",
          "Diagnósticos sobre el ajuste"))
    })
    output$auditoria_variables <- renderTable({
      ruta <- file.path("config","modelado","elegibilidad_anticipatoria_v4.json")
      validate(need(file.exists(ruta),"No se encontró el registro de elegibilidad de variables."))
      decisiones <- jsonlite::fromJSON(ruta,simplifyVector=FALSE)$decisiones
      categorias <- c(principal="Directa en el universo de 28",transformar="Transformada para el universo de 28",
        reconstruir_previa="Revisada para reconstruir su versión previa",sensibilidad_planificacion="Análisis de sensibilidad",
        agrupacion="Identificador para agrupar",excluida="Excluida del universo principal")
      etiquetas_decision <- unname(categorias[vapply(decisiones,`[[`,character(1),"decision")])
      variables <- vapply(decisiones,`[[`,character(1),"variable")
      etiquetas_decision[variables=="proveedor_ultimo"] <- "Reconstruida para trazabilidad; fuera de los 28"
      data.frame(Variable=variables,
        Decisión=etiquetas_decision,
        `Cuándo se conoce`=vapply(decisiones,`[[`,character(1),"disponibilidad"),
        Motivo=vapply(decisiones,`[[`,character(1),"motivo"),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$diag_comparacion <- renderTable({
      x<-comp(); data.frame(Control=c("Misma unidad dentro de cada comparación","Tres cantidades por proyecto","Mínimo para prueba por material"),
        Estado=c("Se agrupa por material y unidad",paste0(sum(complete.cases(x[c("presupuesto","compra","consumo_estimado")]))," observaciones completas"),"3 proyectos comparables"),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$diag_regresion <- renderTable({
      a<-seleccion_actual(); d<-diagnostico_actual()
      validate(need(!is.null(a)&&!is.null(d),"Faltan los resultados anticipatorios."))
      data.frame(Control=c("Respuesta","Universo preparado para selección","Términos retenidos","Método mostrado",
        "Alcance de filtros","Separación temporal","Filas de ajuste","Diagnóstico"),
        Estado=c("Consumo simulado del período / requerimiento total (%)",
          "28 términos anticipatorios preparados",
          if(length(a$terminos))paste(a$terminos,collapse=", ")else"Solo intercepto",
          paste("Regresión lineal múltiple mediante",sub("AIC","BIC",etiqueta_metodo_modelo_v4(a$metodo))),
          paste0("Escenario completo: ",filtros$escenario(),". Proyecto y clasificación no reajustan la regresión."),
          "Calendario separado en ajuste, validación y prueba",
          formato_numero(d$metricas$n_ajuste),"Calculado en ajuste; prueba final fuera de estos diagnósticos"),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$diag_predictoras <- renderTable({
      tabla<-evaluacion_eda_reactiva(); validate(need(!is.null(tabla),"No hay observaciones suficientes para caracterizar las variables."));
      x <- tabla[c("Fuente","Variable","Tipo","N_valido","Faltantes_pct","Evidencia","Candidata para selección","Elegibilidad","Tratamiento_faltantes")]
      names(x) <- c("Fuente", "Variable", "Tipo", "N válido", "% faltante", "Asociación descriptiva", "Candidata para selección", "Motivo", "Tratamiento de faltantes")
      x
    },striped=TRUE,spacing="s")
    output$diag_exclusiones <- renderTable({
      data.frame(
        Variable = c("Cantidad observada del mismo período, cobertura y variables derivadas de la respuesta",
          "Cantidad de referencia total", "Llaves de evento: orden_id, línea_id, recepción_id y movimiento_id",
          "Nombre del proyecto, descripción del material y nombre de actividad",
          "Fechas y listas sin transformación", "Escenario, semilla, ejecución, origen y regla de generación",
          "Salida de consumo de bodega en el mismo período y bandera es_consumo_proxy"),
        Motivo = c("Definen o se calculan directamente desde la respuesta; incluirlas revelaría el valor que se intenta explicar.",
          "Es el denominador del consumo como porcentaje del requerimiento; se evita introducir una dependencia matemática directa. Otras variables de presupuesto permanecen como candidatas.",
          "Identifican filas y no describen condiciones operacionales; no se usan como números ni categorías predictoras.",
          "Son etiquetas duplicadas de códigos que sí se consideran como factores: proyecto_id, material_id y actividad_id.",
          "Se convierten en días desde inicio, días hasta término, mes, número de predecesoras y resúmenes previos; así quedan alineadas con el período.",
          "Escenario se aplica como filtro. Los demás campos describen la generación o trazabilidad del archivo, no la operación.",
          "Pueden incorporar el propio consumo objetivo. Se usan únicamente movimientos estrictamente previos y resúmenes de 28 días."),
        check.names=FALSE
      )
    },striped=TRUE,spacing="s")
    output$diag_supuestos <- renderTable({
      a<-diagnostico_actual()
      validate(need(!is.null(a),"Faltan los diagnósticos anticipatorios."))
      tabla_diagnosticos_modelo_v4(list(diagnosticos=a$diagnosticos))
    },striped=TRUE,spacing="s")
    output$residuos <- renderPlot({
      a<-residuos_actuales(); validate(need(!is.null(a),"Faltan los residuos anticipatorios."))
      ajuste <- a$ajustado; residuo <- a$residuo
      plot(ajuste,residuo,pch=19,col=grDevices::adjustcolor("#007866", alpha.f=.35),xlab="Valores ajustados",ylab="Residuos"); abline(h=0,col="#DC9637",lwd=2)
    })
    output$qq <- renderPlot({a<-residuos_actuales();validate(need(!is.null(a),"Faltan los residuos anticipatorios."));r<-a$residuo;qqnorm(r,pch=19,col=grDevices::adjustcolor("#007866", alpha.f=.5),main="");qqline(r,col="#DC9637",lwd=2)})
  })
}

# -----------------------------------------------------------------------------
# Pestaña 5: resultados y aplicaciones
# -----------------------------------------------------------------------------
guardar_csv_para_excel <- function(tabla, archivo) {
  if (is.null(tabla)) stop("La base empresarial no está disponible para descargar.")
  conexion <- file(archivo, open="wb")
  writeBin(as.raw(c(0xEF,0xBB,0xBF)), conexion)
  close(conexion)
  conexion <- file(archivo, open="a", encoding="UTF-8")
  on.exit(close(conexion))
  utils::write.table(tabla, file=conexion, sep=";", dec=",", row.names=FALSE,
                     col.names=TRUE, quote=TRUE, qmethod="double", na="")
}

resultados_ui <- function(id) {
  ns<-NS(id)
  tagList(
    div(class="section-intro",h2("Resultados y aplicaciones de las tres etapas"),p("El EDA, las comparaciones y el MRP responden a los filtros. La regresión BIC usa consumo simulado y muestra resultados precalculados para el escenario completo.")),
    tabsetPanel(id=ns("etapa_resultado"),
      tabPanel("Etapa 01 · EDA",uiOutput(ns("resultado_eda")),
        div(class="table-card",h3("Bases empresariales consolidadas"),
          p(class="chart-note","Estas descargas contienen Presto y la sábana de materiales por separado, sin programación ni registros operacionales simulados. Conservan las columnas de procedencia agregadas durante la consolidación; Presto también incluye campos calculados o completados con el criterio interno documentado. Los CSV usan punto y coma para abrir cada variable en una columna de Excel en configuración regional chilena; contienen todas las filas y no cambian con los filtros del dashboard."),
          h4("Presto consolidado"),uiOutput(ns("resumen_presto_empresa")),
          tableOutput(ns("muestra_presto_empresa")),
          downloadButton(ns("descargar_presto_empresa"),"Descargar Presto para Excel (CSV)"),
          tags$hr(),
          h4("Sábana de materiales consolidada"),uiOutput(ns("resumen_sabana_empresa")),
          tableOutput(ns("muestra_sabana_empresa")),
          downloadButton(ns("descargar_sabana_empresa"),"Descargar sábana para Excel (CSV)"))),
      tabPanel("Etapa 02 · Comparaciones",
        div(class="catalog-panel",h3("Buscar material"),
          checkboxInput(ns("solo_comparables"),"Mostrar solo materiales comparables",TRUE),
          selectizeInput(ns("material_comparacion"),"Material",choices=NULL,options=list(placeholder="Escriba código o descripción")),
          uiOutput(ns("resumen_comparables"))),
        div(class="model-grid",div(class="chart-card",h3("Comparación por proyecto"),
          p(class="chart-note","El consumo parcial se muestra con una barra rayada: suma solo períodos conocidos y no representa el total. El asterisco señala los proyectos con períodos incompletos."),
          tabsetPanel(id=ns("vista_material"),
            tabPanel("Cantidad",plotOutput(ns("grafico_material_cantidad"),height="420px")),
            tabPanel("CLP de referencia",plotOutput(ns("grafico_material_clp"),height="420px")))),
          div(class="table-card",h3("Prueba general y comparaciones posteriores"),
            p(class="chart-note","Friedman presenta el valor p global; Wilcoxon presenta los valores p pareados antes y después del ajuste de Holm."),
            uiOutput(ns("base_prueba_material")),
            tableOutput(ns("tabla_prueba")))),
        div(class="table-card",h3("Detalle de cantidades por proyecto"),
          tableOutput(ns("detalle_material")),uiOutput(ns("nota_consumo_no_disponible"))),
        div(class="table-card",h3("Equivalente a precio de referencia Presto (CLP)"),
          p(class="chart-note","Cada valor corresponde a cantidad × precio unitario de Presto. No representa un gasto real; el valor de consumo parcial tampoco es un total."),
          tableOutput(ns("detalle_material_clp"))),
        div(class="conditional-note",strong("Recomendación de recopilación"),p("Conviene registrar cada orden con fecha, material, cantidad, precio y proveedor; cada recepción y movimiento de bodega con fecha y cantidad; y el avance observado por actividad y período. Mantener proyecto, actividad, material y unidad facilitará los cruces."))),
      tabPanel("Etapa 03 · Regresión y MRP inicial",
        uiOutput(ns("estado_anticipatorio")),
        div(class="table-card",h3("Variables retenidas por selección automática (BIC)"),
          div(class="conditional-note",strong("Cómo se seleccionaron: "),
            "El EDA revisó 47 variables explicativas; junto con la respuesta se muestran 48 en las matrices. La revisión de disponibilidad antes de la semana, información de la respuesta y redundancia dejó 22 variables directas, 1 transformada y 5 reconstruidas: 28 términos candidatos. Después, Forward, Backward o Stepwise con BIC determinó los términos del modelo. La decisión sobre cada variable se documenta en la pestaña 04."),
          tableOutput(ns("terminos_anticipatorios"))),
        div(class="table-card",h3("Modelo completo y selección BIC en validación temporal"),
          p(class="chart-note","El modelo completo usa los 28 términos candidatos antes de la selección; las categorías generan más de un coeficiente por término. Se compara con Forward, Backward y Stepwise sobre las mismas filas: BIC corresponde al ajuste; RMSE y MAE, a la validación temporal. La referencia se elige por menor RMSE; en caso de empate, por menos coeficientes y luego menor BIC. Si persiste el empate, Forward queda como referencia por una regla fija, sin considerarlo superior. La prueba final no intervino."),
          tableOutput(ns("comparacion_anticipatoria"))),
        div(class="table-card",h3("Tratamientos del modelo BIC en validación temporal"),
          p(class="chart-note","Se comparan el lineal BIC, una relación flexible para días desde el inicio de la actividad y una regresión fraccional. El menor error no implica que se cumplan los supuestos."),
          tableOutput(ns("tratamientos_bic")),uiOutput(ns("conclusion_tratamientos_bic"))),
        div(class="table-card model-equation-card",h3("Modelo seleccionado con BIC"),
          p(class="chart-note",strong("Respuesta: "),"consumo simulado del período como porcentaje del requerimiento total."),
          uiOutput(ns("predictores_anticipatorios")),
          p(class="chart-note","Esta ecuación corresponde al lineal BIC de referencia. La variante flexible se presenta solo como comparación de validación. Los coeficientes se estimaron con datos simulados; no son efectos observados de la empresa."),
          uiOutput(ns("ecuacion_anticipatoria")),
          tags$details(class="quality-details",tags$summary("Ver todos los coeficientes β por categoría"),
            div(style="max-height:420px;overflow:auto;",tableOutput(ns("coeficientes_anticipatorios"))))),
        tags$details(class="quality-details",tags$summary("Ver auditoría histórica de la prueba AIC"),
          div(class="table-card",h3("Prueba final de la corrida AIC anterior"),
            p(class="chart-note","Estos resultados pertenecen a AIC, no al modelo BIC ni a la variante flexible. La prueba abarca solo PRY-008 (casas). 'Filas evaluables' indica respuesta conocida; se generaron predicciones para todas las filas."),
            tableOutput(ns("auditoria_prueba_anticipatoria")),
            p(class="chart-note","En adverso, la referencia de media del ajuste obtuvo menor RMSE que ambos modelos AIC. Esta prueba no valida el desempeño en edificios ni en otros proyectos."))),
        hr(),h3("MRP inicial: requerimientos brutos"),
        selectizeInput(ns("material_mrp"),"Material para planificación",choices=NULL,options=list(placeholder="Escriba código o descripción")),
        div(class="model-grid",div(class="chart-card",h3("Requerimiento bruto por período"),plotOutput(ns("mrp_grafico"),height="330px")),
          div(class="table-card",h3("Próximos períodos"),tableOutput(ns("mrp_tabla")))),
        div(class="conditional-note",strong("Alcance del MRP inicial"),p("La serie muestra necesidades brutas. Un MRP completo requeriría inventario real, recepciones abiertas, stock de seguridad, reglas de lote y tiempos de liberación confirmados.")))
    )
  )
}

resultados_server <- function(id,datos,filtros,comparacion,modelado,modelo_reactivo) {
  moduleServer(id,function(input,output,session){
    anticipatorio <- reactive({
      ruta <- file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4",paste0(filtros$escenario(),".rds"))
      if(!file.exists(ruta)) return(NULL)
      readRDS(ruta)
    })
    metodo_anticipatorio <- reactive({
      x <- anticipatorio(); if(is.null(x)) return(NULL)
      x$modelos[[x$metodo_referencia_validacion]]
    })
    output$estado_anticipatorio <- renderUI({
      x <- anticipatorio(); m <- metodo_anticipatorio()
      if(is.null(m)) return(div(class="conditional-note","Faltan resultados del modelo BIC en esta carpeta."))
      div(class="method-alert",strong("Regresión seleccionada con BIC"),
        p(paste("Escenario:",filtros$escenario(),"· Método:",sub("AIC","BIC",etiqueta_metodo_modelo_v4(m$metodo)),
          "·",m$n_terminos,"términos.","La elección de proyecto no reajusta estos coeficientes.")))
    })
    output$terminos_anticipatorios <- renderTable({
      m <- metodo_anticipatorio(); validate(need(!is.null(m),"Faltan resultados anticipatorios."))
      data.frame(Variable=m$terminos,`Método`=sub("AIC","BIC",etiqueta_metodo_modelo_v4(m$metodo)),check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$comparacion_anticipatoria <- renderTable({
      x <- anticipatorio(); validate(need(!is.null(x),"Faltan resultados anticipatorios."))
      ruta_inicial <- file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4","modelo_completo_28.csv")
      validate(need(file.exists(ruta_inicial),"Falta la comparación del modelo completo de 28 términos."))
      completo <- read.csv(ruta_inicial,stringsAsFactors=FALSE)
      completo <- completo[completo$escenario==filtros$escenario(),,drop=FALSE]
      validate(need(nrow(completo)==1L,"No se encontró el modelo completo para este escenario."))
      z <- rbind(completo,x$comparacion_validacion)
      etiquetas <- vapply(z$metodo,function(m) if(m=="Modelo completo antes de selección")
        "Modelo completo (28 términos)" else sub("AIC","BIC",etiqueta_metodo_modelo_v4(m)),character(1))
      data.frame(Método=etiquetas,
        Términos=z$terminos,Coeficientes=z$coeficientes,BIC=round(z$BIC,1),
        `RMSE validación`=round(z$RMSE_validacion,3),`MAE validación`=round(z$MAE_validacion,3),
        `Filas evaluables`=z$N_validacion,`Respuesta evaluable (%)`=round(100*z$N_validacion/z$filas_validacion,1),
        Referencia=ifelse(z$metodo==x$metodo_referencia_validacion,"Sí","No"),
        check.names=FALSE)
    },striped=TRUE,spacing="s")
    tratamiento_bic <- reactive({
      ruta <- file.path("outputs/modelado_v4/tratamiento_supuestos_bic_v4",paste0(filtros$escenario(),".rds"))
      if(!file.exists(ruta)) return(NULL)
      readRDS(ruta)
    })
    output$tratamientos_bic <- renderTable({
      x <- tratamiento_bic(); validate(need(!is.null(x),"Falta la comparación de tratamientos BIC en esta carpeta."))
      z <- x$validacion
      etiquetas <- c(lineal="Lineal BIC",flexible="Lineal con relación flexible",fraccional="Fraccional quasibinomial")
      data.frame(Modelo=unname(etiquetas[z$modelo]),`RMSE validación`=round(z$RMSE,3),
        `MAE validación`=round(z$MAE,3),`Filas evaluables`=z$N,
        `Predicciones fuera de 0–100`=z$fuera_0_100,check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$conclusion_tratamientos_bic <- renderUI({
      x <- tratamiento_bic(); if(is.null(x)) return(NULL)
      d <- x$diagnosticos
      div(class="conditional-note",strong("Conclusión metodológica"),
        p("La relación flexible obtuvo el menor RMSE de validación en los tres escenarios. RESET, Breusch–Pagan y Shapiro–Wilk siguen con p < 0,001; persiste dependencia residual semanal. Por ello, estos modelos ilustran el proceso estadístico, pero no sustentan una recomendación operativa de compra ni efectos empresariales de los predictores."),
        p(paste0("Correlación residual semanal |r| mediana: lineal ",formato_numero(d$mediana_abs_r_semanal[d$modelo=="lineal"],3),
          "; flexible ",formato_numero(d$mediana_abs_r_semanal[d$modelo=="flexible"],3),".")))
    })
    output$predictores_anticipatorios <- renderUI({
      m <- metodo_anticipatorio(); validate(need(!is.null(m),"Faltan resultados anticipatorios."))
      categorias <- c("mes_periodo","clasificacion_oficial","unidad_material","tipologia_id","tipo_movimiento_previo")
      numericas <- setdiff(m$terminos,categorias)
      factores <- intersect(m$terminos,categorias)
      tagList(p(strong(paste0("Predictores retenidos: ",length(m$terminos)," variables."))),
        p(strong("Numéricos: "),paste(numericas,collapse=", ")),
        p(strong("Categóricos: "),if(length(factores))paste(factores,collapse=", ")else"ninguno"))
    })
    output$ecuacion_anticipatoria <- renderUI({
      m <- metodo_anticipatorio(); validate(need(!is.null(m),"Faltan resultados anticipatorios."))
      categorias <- c("mes_periodo","clasificacion_oficial","unidad_material","tipologia_id","tipo_movimiento_previo")
      numericas <- setdiff(m$terminos,categorias)
      b <- m$beta
      fmt <- function(v)format(signif(v,4),scientific=abs(v)>0&&abs(v)<1e-4,trim=TRUE)
      partes <- vapply(numericas,function(v)if(v%in%names(b))paste0(if(b[[v]]<0)" − "else" + ",fmt(abs(b[[v]]))," × ",v)else"",character(1))
      ecuacion <- paste0("Ŷ = ",fmt(b[["(Intercept)"]]),paste(partes,collapse=""),
        if(any(m$terminos%in%categorias))" + efectos de categorías (detalle desplegable)"else"")
      div(class="model-predictors",p(strong("Ecuación del modelo lineal: "),tags$code(ecuacion)),
        p(class="chart-note","Los factores aportan un coeficiente por nivel frente a una categoría de referencia. La tabla desplegable conserva los valores completos."))
    })
    output$coeficientes_anticipatorios <- renderTable({
      m <- metodo_anticipatorio(); validate(need(!is.null(m),"Faltan resultados anticipatorios."))
      valores <- vapply(unname(m$beta),function(v)format(signif(v,5),scientific=abs(v)>0&&abs(v)<1e-4,trim=TRUE),character(1))
      data.frame(Término=names(m$beta),`Estimación β`=valores,check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$auditoria_prueba_anticipatoria <- renderTable({
      ruta <- "outputs/modelado_v4/auditoria_cobertura_prueba_v4/resumen.csv"
      if(!file.exists(ruta)) return(data.frame(Estado="La auditoría anticipatoria aún no está copiada en esta carpeta."))
      z <- read.csv(ruta, stringsAsFactors=FALSE)
      z <- z[z$escenario==filtros$escenario(),,drop=FALSE]
      if(!nrow(z)) return(data.frame(Estado="Sin auditoría para el escenario seleccionado."))
      data.frame(`Filas de prueba`=z$filas,`Predicciones generadas`=z$pred_lineal_presente,
        `Filas evaluables`=z$ambas_y_respuesta,`Respuesta ausente`=z$respuesta_ausente,
        `RMSE referencia`=round(z$rmse_referencia,3),`RMSE lineal`=round(z$rmse_lineal,3),
        `RMSE fraccional`=round(z$rmse_fraccional,3),check.names=FALSE)
    },striped=TRUE,spacing="s")
    comp<-reactive(filtrar_por_panel(comparacion,filtros,datos)); mod<-reactive({
      base <- modelado()
      if (is.null(base)) return(modelo_vacio_dashboard())
      filtrar_por_panel(base,filtros,datos)
    })
    output$resumen_presto_empresa <- renderUI({
      x <- datos$presto_real_original
      if (is.null(x)) return(p(class="chart-note","Base Presto no disponible."))
      p(class="chart-note",paste0(formato_numero(nrow(x))," registros y ",ncol(x),
        " columnas. Se muestran seis filas y algunas columnas; el CSV para Excel conserva la base completa."))
    })
    output$muestra_presto_empresa <- renderTable({
      x <- datos$presto_real_original
      validate(need(!is.null(x) && nrow(x)>0,"No hay registros Presto disponibles."))
      head(x[c("archivo_origen","subcarpeta","Cod. Partida","Codigo","Descripcion",
        "Unidad","Cantidad","Precio Unit. ($)")],6)
    },striped=TRUE,spacing="s")
    output$descargar_presto_empresa <- downloadHandler(
      filename=function() "presto_consolidado_excel.csv",
      content=function(file) guardar_csv_para_excel(datos$presto_real_original,file),
      contentType="text/csv; charset=UTF-8")
    output$resumen_sabana_empresa <- renderUI({
      x <- datos$batalla_real_original
      if (is.null(x)) return(p(class="chart-note","Sábana de materiales no disponible."))
      p(class="chart-note",paste0(formato_numero(nrow(x))," registros y ",ncol(x),
        " columnas. Se muestran seis filas y algunas columnas; el CSV para Excel conserva la base completa."))
    })
    output$muestra_sabana_empresa <- renderTable({
      x <- datos$batalla_real_original
      validate(need(!is.null(x) && nrow(x)>0,"No hay registros de la sábana disponibles."))
      head(x[c("archivo_origen","subcarpeta","hoja_origen","Recurso","Descripción",
        "Unidad","Cantidad")],6)
    },striped=TRUE,spacing="s")
    output$descargar_sabana_empresa <- downloadHandler(
      filename=function() "sabana_materiales_consolidada_excel.csv",
      content=function(file) guardar_csv_para_excel(datos$batalla_real_original,file),
      contentType="text/csv; charset=UTF-8")
    opciones_comparacion_previas <- reactiveVal(NULL)
    opciones_mrp_previas <- reactiveVal(NULL)
    catalogo_comparables <- reactive({
      x <- comp()
      if (!nrow(x)) return(data.frame())
      claves <- unique(x[c("material_id","unidad_material","material_descripcion")])
      claves$proyectos_completos <- vapply(seq_len(nrow(claves)),function(i){
        z <- x[x$material_id==claves$material_id[i] & x$unidad_material==claves$unidad_material[i],,drop=FALSE]
        sum(complete.cases(z[c("presupuesto","compra","consumo_estimado")]))
      },integer(1))
      claves$comparable <- vapply(seq_len(nrow(claves)),function(i){
        z <- x[x$material_id==claves$material_id[i] & x$unidad_material==claves$unidad_material[i],,drop=FALSE]
        z <- z[complete.cases(z[c("presupuesto","compra","consumo_estimado")]),,drop=FALSE]
        nrow(z)>=3 && all(vapply(z[c("presupuesto","compra","consumo_estimado")],function(v) length(unique(v))>1,logical(1)))
      },logical(1))
      claves
    })
    observe({
      catalogo <- catalogo_comparables()
      x <- comp()
      if (isTRUE(input$solo_comparables)) catalogo <- catalogo[catalogo$comparable,,drop=FALSE]
      if (nrow(catalogo)) catalogo <- catalogo[order(catalogo$material_id,catalogo$unidad_material),,drop=FALSE]
      valores <- paste(catalogo$material_id,catalogo$unidad_material,sep="||")
      disponibles <- if (nrow(catalogo)) vapply(seq_len(nrow(catalogo)),function(i)
        sum(x$material_id==catalogo$material_id[i] & x$unidad_material==catalogo$unidad_material[i]),integer(1)) else integer()
      etiquetas <- if (length(valores)) paste0(catalogo$material_id," · ",catalogo$material_descripcion," [",catalogo$unidad_material,"] · ",catalogo$proyectos_completos," de ",disponibles," proyectos con consumo completo") else character()
      clave_opciones <- paste(c(valores,etiquetas),collapse="\u001f")
      if (identical(clave_opciones,opciones_comparacion_previas())) return()
      seleccionado_actual <- isolate(input$material_comparacion)
      seleccionado <- if(length(valores) && seleccionado_actual %in% valores) seleccionado_actual else if(length(valores)) valores[1] else character()
      freezeReactiveValue(input,"material_comparacion")
      updateSelectizeInput(session,"material_comparacion",choices=setNames(valores,etiquetas),selected=seleccionado,server=TRUE)
      opciones_comparacion_previas(clave_opciones)
    })
    output$resumen_comparables <- renderUI({
      catalogo <- catalogo_comparables(); total <- nrow(catalogo); comparables <- sum(catalogo$comparable)
      p(class="catalog-count",paste(formato_numero(comparables),"materiales comparables de",formato_numero(total),"materiales disponibles con los filtros aplicados."))
    })
    observe({
      req(identical(input$etapa_resultado, "Etapa 03 · Regresión y MRP inicial"))
      x <- mod()
      if (!nrow(x)) return()
      claves <- paste(x$material_id,x$unidad_material,sep="||")
      catalogo <- x[!duplicated(claves),c("material_id","unidad_material","material_descripcion"),drop=FALSE]
      if (nrow(catalogo)) catalogo <- catalogo[order(catalogo$material_id,catalogo$unidad_material),,drop=FALSE]
      valores <- paste(catalogo$material_id,catalogo$unidad_material,sep="||")
      etiquetas <- if (length(valores)) paste0(catalogo$material_id," · ",catalogo$material_descripcion," [",catalogo$unidad_material,"]") else character()
      clave_opciones <- paste(c(valores,etiquetas),collapse="\u001f")
      if (identical(clave_opciones,opciones_mrp_previas())) return()
      seleccionado_actual <- isolate(input$material_mrp)
      seleccionado <- if(length(valores) && seleccionado_actual %in% valores) seleccionado_actual else if(length(valores)) valores[1] else character()
      freezeReactiveValue(input,"material_mrp")
      updateSelectizeInput(session,"material_mrp",choices=setNames(valores,etiquetas),selected=seleccionado,server=TRUE)
      opciones_mrp_previas(clave_opciones)
    })
    material_sel<-reactive({x<-comp();seleccion<-if(is.null(input$material_comparacion)) "" else input$material_comparacion;validate(need(nzchar(seleccion),"No hay materiales comparables para esta selección."));partes<-strsplit(seleccion,"\\|\\|",fixed=FALSE)[[1]];x[x$material_id==partes[1]&x$unidad_material==partes[2],,drop=FALSE]})
    material_detalle<-reactive(resumir_consumo_parcial_material(material_sel(),datos$consumo))
    prueba<-reactive(prueba_material(material_sel()))
    output$resultado_eda<-renderUI({x<-comp();tagList(
      div(class="kpi-grid",kpi_ui("Proyectos incluidos",formato_numero(length(unique(x$proyecto_id))),"Clasificación oficial"),kpi_ui("Materiales identificados",formato_numero(length(unique(x$material_id))),"Código y unidad"),kpi_ui("Escenario",tools::toTitleCase(filtros$escenario()),"Selección activa")),
      div(class="model-grid",div(class="model-card",h3("Qué se logró"),p("Integrar la estructura real de presupuesto con registros simulados de compra, recepción, bodega, consumo y avance para comprobar la trazabilidad.")),div(class="model-card",h3("Qué se recomienda registrar a la empresa"),p("Fechas y líneas de orden, recepciones, movimientos firmados, vínculo con actividad, avance observado y saldo de inventario."))))})
    dibujar_material<-function(x,clp=FALSE){
      validate(need(nrow(x)>0,"No hay proyectos para este material."))
      incompletos<-!is.finite(x$consumo_estimado)
      consumo_visible<-ifelse(incompletos,x$consumo_conocido,x$consumo_estimado)
      m<-rbind(Presupuesto=x$presupuesto,Compra=x$compra,Consumo=consumo_visible)
      if(clp){
        m<-sweep(m,2,x$precio_unitario_referencia,"*")/1e6
        eje<-'Valor a precio de referencia Presto (millones de CLP)'
      } else eje<-paste0('Cantidad acumulada (',unique(x$unidad_material)[1],')')
      colnames(m)<-paste0(x$nombre,ifelse(incompletos," *",""))
      valores<-m[is.finite(m)]
      validate(need(length(valores)>0 && max(valores)>0,
        if(clp) "No hay precios de referencia disponibles para este material." else "No hay cantidades disponibles para este material."))
      colores<-matrix(rep(c("#00453B","#007866","#78BE20"),ncol(m)),nrow=3)
      colores[3,incompletos]<-"#E9BD79"
      par(mar=c(5,19,5,1),cex.axis=1.2,cex.lab=1.2)
      posiciones<-barplot(m,beside=TRUE,col=as.vector(colores),
        horiz=TRUE,las=1,cex.names=1.05,xlab=eje,xlim=c(0,max(valores)*1.35))
      for(i in which(incompletos & is.finite(m[3,]) & m[3,]>0))
        rect(0,posiciones[3,i]-.5,m[3,i],posiciones[3,i]+.5,
          density=22,angle=45,col="#A65E16",border=NA)
      for(j in seq_len(ncol(m))) for(i in seq_len(nrow(m))) {
        valor<-m[i,j]
        if(!is.finite(valor) || valor<0) next
        etiqueta<-if(clp) paste0(formato_numero(valor,if(valor<1) 2 else 1)," M") else formato_cantidad_eda(valor)
        text(valor+max(valores)*.012,posiciones[i,j],labels=etiqueta,pos=4,offset=0,
          cex=1.05,col="#00453B",xpd=FALSE)
      }
      legend("top",inset=c(0,-.16),legend=c("Presupuesto","Compra","Consumo completo","Consumo conocido, parcial"),
        fill=c("#00453B","#007866","#78BE20","#E9BD79"),cex=.95,bty="n",ncol=2,xpd=NA)
    }
    output$grafico_material_cantidad<-renderPlot(dibujar_material(material_detalle()))
    output$grafico_material_clp<-renderPlot(dibujar_material(material_detalle(),clp=TRUE))
    output$base_prueba_material<-renderUI({
      x<-material_sel();completos<-sum(complete.cases(x[c("presupuesto","compra","consumo_estimado")]))
      p(class="chart-note",paste0("Las pruebas usan ",completos," de ",nrow(x),
        " proyectos con las tres cantidades completas. Los proyectos con consumo parcial no entran ni en Friedman ni en Wilcoxon. Un guion indica que no se puede calcular la comparación; si dos cantidades son iguales, no hay diferencias para probar."))
    })
    output$tabla_prueba<-renderTable({
      p<-prueba(); if(!isTRUE(p$ok)) return(data.frame(Resultado=p$mensaje))
      tabla<-rbind(data.frame(Comparacion="Prueba general de Friedman",`p sin ajustar`=p$friedman$p.value,`p ajustado (Holm)`=NA_real_,check.names=FALSE),p$comparaciones)
      formato_p<-function(v) vapply(v,function(valor) if(!is.finite(valor)) "—" else if(valor<0.001) "< 0,001" else formato_numero(valor,4),character(1))
      tabla$`p sin ajustar`<-formato_p(tabla$`p sin ajustar`)
      tabla$`p ajustado (Holm)`<-formato_p(tabla$`p ajustado (Holm)`)
      tabla
    },striped=TRUE,spacing="s")
    output$detalle_material<-renderTable({
      x<-material_detalle();validate(need(nrow(x)>0,"No hay proyectos para este material."))
      diferencia<-function(valor) if(is.finite(valor)) formato_numero(valor,1) else "—"
      consumo_texto<-vapply(seq_len(nrow(x)),function(i){
        if(is.finite(x$consumo_estimado[i])) return(formato_cantidad_eda(x$consumo_estimado[i]))
        if(is.finite(x$consumo_conocido[i])) return(paste0(formato_numero(x$consumo_conocido[i],2)," (parcial)"))
        "Sin dato"
      },character(1))
      estado<-ifelse(is.finite(x$consumo_estimado),"Total completo",
        paste0("Parcial: ",x$periodos_conocidos," de ",x$periodos_registrados," períodos con dato"))
      data.frame(Proyecto=x$nombre,Unidad=x$unidad_material,
        Presupuesto=vapply(x$presupuesto,formato_cantidad_eda,character(1)),
        Compra=vapply(x$compra,formato_cantidad_eda,character(1)),
        `Consumo estimado`=consumo_texto,
        `Presupuesto − consumo`=vapply(x$presupuesto-x$consumo_estimado,diferencia,character(1)),
        `Compra − consumo`=vapply(x$compra-x$consumo_estimado,diferencia,character(1)),
        `Estado del consumo`=estado,
        check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$detalle_material_clp<-renderTable({
      x<-material_detalle();validate(need(nrow(x)>0,"No hay proyectos para este material."))
      dinero<-function(valor) if(is.finite(valor)) paste0("$",formato_numero(valor)) else "Sin precio de referencia"
      consumo_valor<-vapply(seq_len(nrow(x)),function(i){
        cantidad<-if(is.finite(x$consumo_estimado[i])) x$consumo_estimado[i] else x$consumo_conocido[i]
        precio<-x$precio_unitario_referencia[i]
        if(!is.finite(cantidad)) return("Sin dato de consumo")
        if(!is.finite(precio)) return("Sin precio de referencia")
        paste0(if(is.finite(x$consumo_estimado[i])) "" else "Parcial: ",dinero(cantidad*precio))
      },character(1))
      data.frame(Proyecto=x$nombre,
        Presupuesto=vapply(x$presupuesto*x$precio_unitario_referencia,dinero,character(1)),
        Compra=vapply(x$compra*x$precio_unitario_referencia,dinero,character(1)),
        `Consumo estimado`=consumo_valor,check.names=FALSE)
    },striped=TRUE,spacing="s")
    output$nota_consumo_no_disponible<-renderUI({
      x<-material_detalle();faltan<-x[!is.finite(x$consumo_estimado),,drop=FALSE]
      if(!nrow(faltan)) return(NULL)
      items<-lapply(seq_len(nrow(faltan)),function(i){
        cantidad<-if(is.finite(faltan$consumo_conocido[i]))
          paste0(formato_numero(faltan$consumo_conocido[i],2)," ",faltan$unidad_material[i]," conocidos") else "sin cantidad atribuida conocida"
        fechas<-faltan$periodos_incompletos[i]
        tags$li(paste0(faltan$nombre[i],": ",cantidad,"; ",faltan$periodos_conocidos[i],
          " de ",faltan$periodos_registrados[i]," períodos registrados con dato",
          if(nzchar(fechas)) paste0("; período(s) incompleto(s): ",fechas) else "","."))
      })
      div(class="conditional-note",strong("Consumo estimado parcial: "),
        p("Las cantidades conocidas no son totales. Estos proyectos no entran en Friedman ni en Wilcoxon; el período faltante no se considera cero."),
        do.call(tags$ul,items))
    })
    output$estado_modelo<-renderUI({a<-modelo_reactivo();div(class=if(isTRUE(a$ok)) "method-alert" else "conditional-note",
      strong(if(isTRUE(a$ok)) paste(a$tipo_modelo,"dentro de la simulación") else "Regresión no disponible"),
      p(if(isTRUE(a$ok))paste("Escenario:",a$escenario,"· Método:",a$metodo_final,
        if(a$es_referencia)"· Referencia elegida con validación."else paste0("· La referencia del escenario es ",etiqueta_metodo_modelo_v4(a$referencia),"."),
        "Proyecto y clasificación no reajustan esta fórmula.")else paste(a$mensaje,collapse=" ")))})
    output$seleccion_variables<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));a$seleccion},striped=TRUE,spacing="s")
    output$comparacion_modelos<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));a$comparacion_modelos},digits=6,striped=TRUE,spacing="s")
    output$predictores_modelo<-renderUI({
      a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje))
      seleccionados<-a$terminos
      texto<-if(length(seleccionados)) paste(seleccionados,collapse="; ") else "El procedimiento retuvo solo el intercepto."
      div(class="model-predictors",strong("Predictores retenidos: "),texto)
    })
    output$ecuacion_modelo<-renderUI({
      a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje))
      terminos<-a$coeficientes$termino
      betas<-a$coeficientes$estimacion
      fmt<-function(x)if(abs(x)>0&&abs(x)<1e-4)formatC(abs(x),format="e",digits=4,decimal.mark=",")else formatC(abs(x),format="f",digits=4,decimal.mark=",")
      posicion_intercepto<-match("(Intercept)",terminos)
      if(is.na(posicion_intercepto)) {
        ecuacion<-"Ŷ = 0"
        indices<-seq_along(terminos)
      } else {
        ecuacion<-paste0("Ŷ = ",if(abs(betas[posicion_intercepto])>0&&abs(betas[posicion_intercepto])<1e-4)formatC(betas[posicion_intercepto],format="e",digits=4,decimal.mark=",")else formatC(betas[posicion_intercepto],format="f",digits=4,decimal.mark=","))
        indices<-setdiff(seq_along(terminos),posicion_intercepto)
      }
      if(length(indices)) for(i in indices) {
        signo<-if(betas[i]<0) " − " else " + "
        ecuacion<-paste0(ecuacion,signo,fmt(betas[i])," × ",terminos[i])
      }
      div(style="background:#F2F8F6;border-left:4px solid #007866;border-radius:8px;padding:14px;margin:10px 0 16px;overflow-wrap:anywhere;line-height:1.8;",
          tags$code(ecuacion))
    })
    output$coeficientes_modelo<-renderTable({
      a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje))
      x<-a$coeficientes[c("termino","estimacion","SE_OLS_usual","SE_HC3","SE_CL_actividad_HC1","SE_CL_stock_HC1","SE_CL_doble_HC1_raw")]
      x$Beta<-paste0("β",seq_len(nrow(x))-1L)
      x<-x[c("Beta","termino","estimacion","SE_OLS_usual","SE_HC3","SE_CL_actividad_HC1","SE_CL_stock_HC1","SE_CL_doble_HC1_raw")]
      names(x)<-c("Beta","Predictor o término","Estimación","EE usual","EE HC3","EE por actividad","EE por stock","EE doble agrupación")
      x
    },digits=8,striped=TRUE,spacing="s")
    output$prueba_modelo<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));a$prueba},digits=7,striped=TRUE,spacing="s")
    output$sensibilidad_modelo<-renderTable({a<-modelo_reactivo();validate(need(isTRUE(a$ok),a$mensaje));a$sensibilidad},digits=4,striped=TRUE,spacing="s")
    mrp<-reactive({x<-mod();req(input$material_mrp);partes<-strsplit(input$material_mrp,"\\|\\|")[[1]];x<-x[x$material_id==partes[1]&x$unidad_material==partes[2],,drop=FALSE];aggregate(cantidad_presupuestada_periodo~periodo,x,sum,na.rm=TRUE)})
    output$mrp_grafico<-renderPlot({x<-mrp();validate(need(nrow(x)>0,"Seleccione un material."));plot(x$periodo,x$cantidad_presupuestada_periodo,type="h",lwd=6,col="#007866",xlab="Semana",ylab="Requerimiento bruto del material")})
    output$mrp_tabla<-renderTable({x<-mrp();x<-x[order(x$periodo),];fechas<-x$periodo;if(!inherits(fechas,"Date")){fechas<-if(is.numeric(fechas))as.Date(fechas,origin="1970-01-01")else as.Date(as.character(fechas))};salida<-data.frame(`Semana que comienza`=format(fechas,"%d/%m/%Y"),`Requerimiento bruto`=vapply(x$cantidad_presupuestada_periodo,function(v)formato_numero(v,3),character(1)),check.names=FALSE);head(salida,12)},striped=TRUE,spacing="s")
  })
}

# ==============================================================================
# 06 · ESTILOS VISUALES
# ==============================================================================

estilos_dashboard <- paste(c(
  ":root { --ink:#00453B; --muted:#4D4D4D; --surface:#ffffff; --canvas:#F2F8F6; --line:#D6E5DF; --base:#007866; --lime:#78BE20; --gold:#DC9637; }",
  "body { background:var(--canvas); color:var(--ink); font-family:\"Segoe UI\", Arial, sans-serif; }",
  ".container-fluid { padding:0; }",
  ".topbar { position:relative; background:linear-gradient(120deg,#00453B,#007866); color:white; display:flex; align-items:center; justify-content:space-between; gap:24px; padding:18px 30px; border-bottom:5px solid #78BE20; box-shadow:0 3px 12px rgba(0,69,59,.18); }",
  ".brand-block { min-width:0; }",
  ".brand-block h1 { font-size:25px; margin:2px 0 4px; font-weight:650; }",
  ".project-label { display:block; color:#D8F0E7; font-size:11px; font-weight:750; letter-spacing:.08em; text-transform:uppercase; }",
  ".brand-block p { margin:0; color:#F2F8F6; }",
  ".app-shell { display:grid; grid-template-columns:260px minmax(0,1fr); min-height:calc(100vh - 90px); }",
  ".filter-panel { background:#E8F2EE; border-right:1px solid var(--line); padding:24px 20px; }",
  ".filter-panel h2 { font-size:19px; margin-top:0; }",
  ".filter-help { color:var(--muted); font-size:12px; line-height:1.45; }",
  ".empty-filter,.empty-state { background:#FFF7E8; border:1px solid #DC9637; border-radius:9px; padding:12px; color:#654d0c; }",
  ".scenario-help { border-left:4px solid var(--base); background:white; border-radius:6px; padding:9px 10px; font-size:12px; line-height:1.4; margin:-7px 0 14px; }",
  ".scenario-favorable { border-left-color:#78BE20; }.scenario-base { border-left-color:#007866; }.scenario-adverso { border-left-color:#DC9637; }",
  ".content-panel { padding:10px 26px 32px; overflow:hidden; }",
  ".nav-tabs { border-bottom:1px solid var(--line); margin-bottom:20px; }",
  ".nav-tabs>li>a { color:#486071; }",
  ".nav-tabs>li.active>a { color:var(--base); font-weight:700; border-bottom:3px solid var(--base); }",
  ".kpi-grid { display:grid; grid-template-columns:repeat(3,minmax(180px,1fr)); gap:14px; margin-bottom:18px; }",
  ".kpi-card,.chart-card,.table-card,.pending-panel,.method-card,.model-card { background:var(--surface); border:1px solid var(--line); border-radius:12px; box-shadow:0 4px 14px rgba(0,69,59,.06); }",
  ".kpi-card { padding:16px 18px; min-height:112px; display:flex; flex-direction:column; }",
  ".kpi-label { color:var(--muted); font-size:13px; font-weight:650; }",
  ".kpi-value { font-size:25px; margin:8px 0 2px; }",
  ".kpi-help { color:#7d8e9c; font-size:12px; }",
  ".chart-card,.table-card,.pending-panel { padding:18px 20px; margin-bottom:18px; }",
  ".chart-card h3,.table-card h3 { font-size:16px; margin:0 0 10px; }",
  ".pending-panel { margin-top:20px; min-height:220px; }",
  ".section-intro { margin:4px 0 18px; }.section-intro h2 { color:#00453B; margin-bottom:4px; }.section-intro p { color:#4D4D4D; }",
  ".method-alert { background:#E8F2EE; border-left:5px solid #78BE20; padding:14px 16px; margin-bottom:18px; border-radius:7px; }",
  ".method-alert p { margin:5px 0 0; }.method-card { padding:18px 20px; margin-bottom:18px; }",
  ".model-grid { display:grid; grid-template-columns:repeat(2,minmax(220px,1fr)); gap:14px; }.model-card { padding:16px 18px; }.model-card h3 { color:#007866; margin-top:0; }",
  ".kpi-grid-four { grid-template-columns:repeat(4,minmax(160px,1fr)); }",
  ".btn-default { background:#007866; color:white; border-color:#007866; }.btn-default:hover { background:#00453B; color:white; border-color:#00453B; }",
  ".model-run-control { background:#ffffff; border:1px solid var(--line); border-radius:9px; padding:12px; margin-top:10px; }",
  ".model-run-control h3 { color:var(--ink); font-size:15px; margin:0 0 7px; }",
  ".model-run-control .btn { width:100%; white-space:normal; margin:4px 0 8px; }",
  ".model-run-status { color:var(--muted); font-size:11px; line-height:1.4; }",
  ".model-run-success { color:#007866; font-weight:700; }",
  ".report-disabled { background:#858585; color:white; border:0; opacity:.65; padding:9px 14px; }",
  "@media (max-width:1000px) { .app-shell{grid-template-columns:1fr}.filter-panel{border-right:0;border-bottom:1px solid var(--line)}.kpi-grid,.kpi-grid-four,.model-grid{grid-template-columns:repeat(2,1fr)} }",
  "@media (max-width:650px) { .topbar{align-items:flex-start;gap:12px}.brand-block h1{font-size:20px}.kpi-grid{grid-template-columns:1fr}.content-panel{padding:10px 14px 24px} }",
  "",
  ".provenance-guide { background:#ffffff; border:1px solid var(--line); border-left:5px solid var(--base); border-radius:10px; padding:14px 16px; margin-bottom:18px; }",
  ".provenance-guide p { color:var(--muted); margin:5px 0 10px; }",
  ".origin-legend { display:flex; flex-wrap:wrap; gap:8px; }",
  ".origin-chip { display:inline-flex; align-items:center; border-radius:999px; padding:3px 9px; font-size:11px; font-weight:700; letter-spacing:.01em; }",
  ".origin-real { background:#E2F0D2; color:#315c00; }",
  ".origin-simulado { background:#FFF0D8; color:#744b00; }",
  ".origin-derivado { background:#DDEFEA; color:#00453B; }",
  ".data-methodology { margin:0 0 20px; }",
  ".data-methodology-heading { margin-bottom:10px; }",
  ".data-methodology-heading h3 { font-size:17px; margin:0 0 4px; color:#00453B; }",
  ".data-methodology-heading p { margin:0; color:var(--muted); font-size:13px; }",
  ".data-method-grid { display:grid; grid-template-columns:repeat(3,minmax(220px,1fr)); gap:12px; align-items:start; }",
  ".data-method-card { background:#ffffff; border:1px solid var(--line); border-radius:10px; box-shadow:0 3px 10px rgba(0,69,59,.05); overflow:hidden; }",
  ".data-method-card summary { cursor:pointer; list-style:none; display:flex; justify-content:space-between; align-items:center; gap:10px; padding:13px 14px; color:#00453B; }",
  ".data-method-card summary::-webkit-details-marker { display:none; }",
  ".data-method-card summary::before { content:\"+\"; font-size:18px; color:#007866; font-weight:700; }",
  ".data-method-card[open] summary::before { content:\"−\"; }",
  ".data-method-title { flex:1; font-weight:700; }",
  ".data-method-body { border-top:1px solid var(--line); padding:12px 14px 14px; color:var(--muted); font-size:12px; line-height:1.45; }",
  ".method-field { margin-bottom:10px; }",
  ".method-field p { margin:3px 0 0; }",
  ".method-field ul { padding-left:18px; margin:5px 0 0; }",
  ".method-reference { color:#007866; }",
  ".method-opportunity { background:#E8F2EE; border-left:3px solid #78BE20; padding:8px 9px; border-radius:5px; color:#00453B; }",
  ".chart-note { color:var(--muted); font-size:12px; line-height:1.45; margin:-3px 0 10px; }",
  "@media (max-width:1100px) { .data-method-grid{grid-template-columns:1fr 1fr} }",
  "@media (max-width:700px) { .data-method-grid{grid-template-columns:1fr} }",
  "",
  ".chart-explanation { margin-top:12px; padding-top:11px; border-top:1px solid var(--line); font-size:12px; line-height:1.5; }",
  ".chart-explanation-advanced { background:#F7FBF9; border:1px solid var(--line); border-left:4px solid var(--base); border-radius:7px; padding:11px 12px; }",
  ".chart-how-to { color:var(--muted); margin:0 0 7px; }",
  ".chart-interpretation { color:#00453B; margin:0 0 6px; }",
  ".chart-caution { color:#76510a; background:#FFF7E8; border-radius:5px; margin:7px 0 0; padding:7px 8px; }",
  "",
  ".catalog-panel { background:#ffffff; border:1px solid var(--line); border-radius:12px; padding:16px 18px 8px; margin-bottom:14px; box-shadow:0 4px 14px rgba(0,69,59,.05); }",
  ".catalog-panel h3 { margin:0 0 4px; font-size:17px; }",
  ".catalog-help { color:var(--muted); font-size:13px; margin:0 0 12px; }",
  ".catalog-base-card,.catalog-variable-card,.catalog-placeholder { background:#ffffff; border:1px solid var(--line); border-radius:12px; padding:17px 19px; margin-bottom:16px; box-shadow:0 4px 14px rgba(0,69,59,.05); }",
  ".catalog-base-card { border-left:5px solid var(--base); }",
  ".catalog-variable-card { border-left:5px solid var(--lime); }",
  ".catalog-placeholder { border-style:dashed; color:var(--muted); }",
  ".catalog-placeholder p { margin:4px 0 0; }",
  ".catalog-title-row { display:flex; justify-content:space-between; align-items:flex-start; gap:12px; margin-bottom:12px; }",
  ".catalog-title-row h3 { margin:0; color:#00453B; font-size:18px; }",
  ".catalog-facts,.variable-detail-grid { display:grid; grid-template-columns:repeat(2,minmax(240px,1fr)); gap:10px 18px; }",
  ".catalog-facts>div,.variable-detail-grid>div { background:#F7FBF9; border-radius:7px; padding:10px 11px; }",
  ".catalog-facts p,.variable-detail-grid p { color:var(--muted); margin:4px 0 0; font-size:12px; line-height:1.45; }",
  ".catalog-facts .method-opportunity { grid-column:1/-1; background:#E8F2EE; }",
  ".catalog-count { color:#007866; font-weight:650; margin:12px 0 0; }",
  ".variable-type-chip { border-radius:999px; background:#E8F2EE; color:#00453B; padding:4px 9px; font-size:11px; font-weight:700; }",
  ".variable-catalog-table { overflow-x:auto; }",
  ".quality-details { background:#ffffff; border:1px solid var(--line); border-radius:10px; margin-bottom:14px; overflow:hidden; }",
  ".quality-details>summary { cursor:pointer; padding:14px 17px; font-weight:700; color:#00453B; }",
  ".quality-details[open]>summary { border-bottom:1px solid var(--line); }",
  ".quality-details>.row,.quality-details>.table-card { margin:14px; }",
  "@media (max-width:800px) { .catalog-facts,.variable-detail-grid{grid-template-columns:1fr}.catalog-facts .method-opportunity{grid-column:auto}.catalog-title-row{flex-direction:column} }",
  "",
  ".technical-detail { margin-top:8px; border-top:1px dashed var(--line); padding-top:7px; color:var(--muted); }",
  ".technical-detail summary { cursor:pointer; color:#007866; font-weight:650; font-size:12px; }",
  ".technical-detail p { margin:6px 0 0; font-size:12px; line-height:1.45; }",
  "",
  "",
  ".eda-decision-box { background:#ffffff; border:1px solid var(--line); border-left:5px solid var(--gold); border-radius:10px; padding:15px 18px; margin-bottom:18px; }",
  ".eda-decision-box h3 { margin:0 0 8px; font-size:17px; color:var(--ink); }",
  ".eda-decision-box ul { margin:0; padding-left:20px; color:var(--muted); line-height:1.55; }",
  ".commitment-strip { display:grid; grid-template-columns:repeat(6,minmax(120px,1fr)); gap:8px; margin:0 0 22px; }",
  ".commitment-item { display:flex; flex-direction:column; gap:3px; padding:11px; border-radius:9px; border:1px solid var(--line); background:#ffffff; }",
  ".commitment-item strong { font-size:18px; color:var(--ink); }",
  ".commitment-item span { font-size:12px; font-weight:700; }",
  ".commitment-item small { font-size:10px; }",
  ".commitment-item.committed { border-top:4px solid var(--lime); }",
  ".commitment-item.committed small { color:#315c00; }",
  ".commitment-item.conditioned { border-top:4px solid var(--gold); }",
  ".commitment-item.conditioned small { color:#76510a; }",
  ".model-section-title { color:var(--ink); font-size:18px; margin:22px 0 4px; }",
  ".model-section-help { color:var(--muted); margin:0 0 12px; }",
  ".model-detail-grid { display:grid; grid-template-columns:1fr; gap:12px; }",
  ".model-detail-card { background:#ffffff; border:1px solid var(--line); border-radius:11px; box-shadow:0 4px 14px rgba(0,69,59,.05); overflow:hidden; }",
  ".model-detail-card>summary { position:relative; cursor:pointer; list-style:none; display:grid; grid-template-columns:90px 1fr auto; gap:12px; align-items:center; padding:15px 17px; }",
  ".model-detail-card>summary::-webkit-details-marker { display:none; }",
  ".model-detail-card>summary::before { content:\"+\"; color:var(--base); font-size:20px; font-weight:700; position:absolute; }",
  ".model-detail-card[open]>summary::before { content:\"−\"; }",
  ".model-stage { margin-left:22px; color:var(--base); font-size:12px; font-weight:800; }",
  ".model-title { color:var(--ink); font-weight:750; }",
  ".model-status { border-radius:999px; padding:4px 9px; font-size:10px; font-weight:750; white-space:nowrap; }",
  ".status-pending { background:#FFF0D8; color:#744b00; }",
  ".status-candidate { background:#DDEFEA; color:#00453B; }",
  ".model-detail-body { border-top:1px solid var(--line); padding:14px 17px 17px; display:grid; grid-template-columns:repeat(2,minmax(260px,1fr)); gap:11px; }",
  ".model-field { background:#F7FBF9; border-radius:7px; padding:10px 11px; }",
  ".model-field p { color:var(--muted); margin:4px 0 0; font-size:12px; line-height:1.5; }",
  ".model-detail-body>.method-opportunity,.model-references { grid-column:1/-1; }",
  ".model-references { color:var(--muted); font-size:12px; }",
  ".model-references ul { margin:5px 0 0; padding-left:18px; }",
  ".model-references a { color:var(--base); }",
  ".conditional-note { background:#FFF7E8; border-left:5px solid var(--gold); border-radius:8px; padding:13px 15px; margin:10px 0 13px; color:#654d0c; }",
  ".conditional-note p { margin:4px 0 0; }",
  ".future-stage-grid { display:grid; grid-template-columns:repeat(3,minmax(220px,1fr)); gap:12px; }",
  ".future-stage-card { background:#ffffff; border:1px solid var(--line); border-top:4px solid var(--gold); border-radius:10px; padding:14px 15px; }",
  ".future-stage-card h3 { color:var(--ink); font-size:15px; margin:0 0 8px; }",
  ".future-stage-card p { color:var(--muted); font-size:12px; line-height:1.45; margin:6px 0; }",
  ".future-stage-card small { color:#76510a; }",
  "@media (max-width:1100px) { .commitment-strip{grid-template-columns:repeat(3,1fr)}.future-stage-grid{grid-template-columns:1fr}.model-detail-body{grid-template-columns:1fr}.model-detail-body>.method-opportunity,.model-references{grid-column:auto} }",
  "@media (max-width:700px) { .commitment-strip{grid-template-columns:repeat(2,1fr)}.model-detail-card>summary{grid-template-columns:1fr}.model-stage{margin-left:22px}.model-status{justify-self:start} }",
  "",
  ".topbar-actions { display:flex; align-items:center; gap:12px; flex:0 0 auto; }",
  ".company-logo { width:245px; height:72px; object-fit:cover; object-position:center; background:#fff; border-radius:8px; }",
  ".authors-menu { position:relative; }",
  ".authors-menu>summary { cursor:pointer; list-style:none; display:grid; place-items:center; width:38px; height:38px; border:1px solid rgba(255,255,255,.65); border-radius:50%; color:white; font-size:27px; line-height:1; user-select:none; }",
  ".authors-menu>summary::-webkit-details-marker { display:none; }",
  ".authors-menu[open]>summary { background:rgba(255,255,255,.14); }",
  ".authors-card { position:absolute; z-index:100; right:0; top:46px; width:290px; padding:15px 17px; background:#fff; color:#00453B; border:1px solid var(--line); border-radius:10px; box-shadow:0 12px 30px rgba(0,35,31,.24); }",
  ".authors-card p { margin:5px 0; color:#4D4D4D; font-size:12px; }",
  ".authors-card hr { border:0; border-top:1px solid var(--line); margin:10px 0; }",
  ".origin-definitions { display:grid; grid-template-columns:repeat(3,minmax(180px,1fr)); gap:8px; margin-top:10px; }",
  ".origin-definition { background:#F7FBF9; border:1px solid var(--line); border-radius:9px; padding:11px 12px; color:var(--muted); font-size:11px; line-height:1.4; }",
  ".origin-definition .origin-chip { margin-bottom:7px; }",
  ".brief-need { background:#E9F2E2; border-left:5px solid var(--lime); border-radius:11px; padding:15px 18px; margin-bottom:13px; }",
  ".brief-need strong,.brief-question strong { color:var(--ink); margin-right:5px; }",
  ".brief-decision { background:#2C6048; color:white; border-radius:11px; padding:16px 20px; text-align:center; margin-bottom:13px; font-weight:750; }",
  ".brief-questions { display:grid; grid-template-columns:1fr 1fr; gap:12px; margin-bottom:20px; }",
  ".brief-question { border-radius:11px; padding:15px 18px; }",
  ".brief-primary { background:#E9F2E2; }.brief-secondary { background:#F1F2F2; }",
  ".proposal-hero { background:linear-gradient(135deg,#00453B 0%,#176B57 100%); color:#fff; border-radius:16px; padding:24px 27px; margin:4px 0 22px; box-shadow:0 10px 24px rgba(0,69,59,.12); }",
  ".proposal-kicker { display:inline-block; color:#D5EB9C; font-size:.78rem; font-weight:800; letter-spacing:.07em; text-transform:uppercase; margin-bottom:7px; }",
  ".proposal-hero h2 { color:#fff; font-size:clamp(1.45rem,2.4vw,2.15rem); line-height:1.15; margin:0 0 9px; }",
  ".proposal-hero>p { color:#ECF5F1; max-width:980px; margin:0 0 16px; }",
  ".proposal-decision { display:grid; grid-template-columns:auto 1fr; gap:10px 16px; align-items:start; background:rgba(255,255,255,.11); border:1px solid rgba(255,255,255,.22); border-radius:11px; padding:13px 15px; }",
  ".proposal-decision strong { color:#D5EB9C; white-space:nowrap; }.proposal-decision span { font-weight:650; }",
  ".proposal-literature-intro { margin-bottom:12px; }",
  ".proposal-evidence-grid { display:grid; grid-template-columns:repeat(3,minmax(0,1fr)); gap:12px; align-items:start; margin-bottom:18px; }",
  ".proposal-evidence-card { background:#fff; border:1px solid #CFE0DA; border-radius:13px; overflow:hidden; box-shadow:0 5px 16px rgba(0,69,59,.06); }",
  ".proposal-evidence-card>summary { list-style:none; display:grid; grid-template-columns:auto 1fr; gap:6px 14px; align-items:center; min-height:132px; padding:18px; cursor:pointer; position:relative; }",
  ".proposal-evidence-card>summary::-webkit-details-marker { display:none; }",
  ".proposal-evidence-card>summary:hover { background:#F5F9F7; }",
  ".proposal-evidence-number { grid-row:1/3; display:grid; place-items:center; width:38px; height:38px; border-radius:50%; background:#E7F0C9; color:#315B19; font-weight:850; }",
  ".proposal-evidence-heading { display:flex; flex-direction:column; gap:4px; padding-right:12px; }",
  ".proposal-evidence-area { color:#17745F; font-size:.88rem; font-weight:800; letter-spacing:.035em; text-transform:uppercase; }",
  ".proposal-evidence-heading strong { color:#073F36; font-size:1.18rem; line-height:1.3; }",
  ".proposal-evidence-toggle { grid-column:2; color:#65726E; font-size:.92rem; font-weight:700; }",
  ".proposal-evidence-toggle::after { content:\" +\"; color:#00856A; font-size:1rem; }.proposal-evidence-card[open] .proposal-evidence-toggle::after { content:\" −\"; }",
  ".proposal-evidence-card[open]>summary { background:#F1F7F4; border-bottom:1px solid #D8E5E0; min-height:auto; }",
  ".proposal-evidence-body { padding:18px 19px 20px; }",
  ".proposal-evidence-field { margin-bottom:15px; }.proposal-evidence-field strong { color:#00453B; font-size:.98rem; }.proposal-evidence-field p { margin:5px 0 0; color:#4B5653; font-size:1rem; line-height:1.58; }",
  ".proposal-evidence-contribution { background:#F1F6E7; border-left:3px solid #A8C800; border-radius:6px; padding:10px 11px; }",
  ".proposal-evidence-link { display:inline-flex; margin-top:3px; color:#007C66; font-size:.98rem; font-weight:750; text-decoration:none; }.proposal-evidence-link:hover { text-decoration:underline; }",
  ".literature-bridge { display:grid; grid-template-columns:auto 1fr; gap:14px; align-items:center; background:#E8F2EE; border:1px solid #C6DDD4; border-radius:13px; padding:15px 18px; margin:6px 0 21px; }",
  ".literature-bridge-icon { display:grid; place-items:center; width:40px; height:40px; border-radius:50%; background:#007C66; color:#fff; font-size:1.35rem; font-weight:800; }.literature-bridge strong { color:#00453B; }.literature-bridge p { margin:3px 0 0; color:#40534D; }",
  ".research-question-heading { margin:0 0 10px; }.research-question-heading>span { color:#00453B; font-size:1.28rem; font-weight:800; }.research-question-heading p { color:#56635F; margin:3px 0 0; }",
  ".research-questions .brief-question { border:1px solid transparent; padding:21px 23px; }.research-questions .brief-primary { border-color:#CFE3B2; }.research-questions .brief-secondary { border-color:#D9DEDC; }",
  ".question-label { display:inline-block; color:#00453B; font-size:.94rem; font-weight:850; letter-spacing:.045em; text-transform:uppercase; margin-bottom:10px; }.research-questions p { font-size:1.24rem; font-weight:680; line-height:1.5; margin:0 0 12px; }.research-questions small { color:#5F6C68; font-size:1rem; line-height:1.45; }",
  ".scope-note { border-left:4px solid #D89B2B; background:#FFF7E8; border-radius:8px; padding:13px 15px; margin:-5px 0 22px; }.scope-note strong { color:#6F4A08; }.scope-note p { margin:4px 0 0; color:#644F29; }",
  ".analysis-flow { display:grid; grid-template-columns:1fr auto 1fr auto 1fr auto 1fr auto 1fr; gap:8px; align-items:center; margin:2px 0 18px; }",
  ".flow-step-card { background:#fff; border:1px solid var(--line); border-top:4px solid var(--base); border-radius:10px; padding:12px; min-height:100px; display:flex; flex-direction:column; }",
  ".flow-step-card strong { color:var(--lime); font-size:20px; }.flow-step-card span { color:var(--ink); font-weight:750; }.flow-step-card small { color:var(--muted); margin-top:5px; }",
  ".flow-arrow { color:var(--base); font-size:22px; font-weight:750; }",
  ".eda-pass,.eda-stop { display:inline-block; border-radius:999px; padding:4px 9px; margin:6px 0 8px; font-size:11px; font-weight:750; }",
  ".eda-pass { background:#E2F0D2; color:#315c00; }.eda-stop { background:#FFF0D8; color:#744b00; }",
  "@media (max-width:1100px) { .proposal-evidence-grid{grid-template-columns:1fr}.proposal-evidence-card>summary{min-height:auto} }",
  "@media (max-width:900px) { .brief-questions{grid-template-columns:1fr}.analysis-flow{grid-template-columns:1fr}.flow-arrow{transform:rotate(90deg);justify-self:center}.proposal-decision{grid-template-columns:1fr}.proposal-decision strong{white-space:normal} }",
  ".scenario-table,.requirements-table { width:100%; border-collapse:collapse; color:var(--muted); font-size:12px; }",
  ".scenario-table th,.scenario-table td,.requirements-table th,.requirements-table td { border-bottom:1px solid var(--line); padding:9px 8px; text-align:left; vertical-align:top; }",
  ".scenario-table th,.requirements-table th { color:var(--ink); background:#F2F8F6; font-weight:750; }",
  ".scenario-dot { display:inline-block; width:10px; height:10px; border-radius:50%; margin-right:7px; }",
  ".scenario-dot-favorable { background:#78BE20; }.scenario-dot-base { background:#007866; }.scenario-dot-adverso { background:#DC9637; }",
  ".order-line-help { margin-bottom:18px; }",
  ".data-readiness-grid { display:grid; grid-template-columns:1fr 1fr; gap:14px; margin:0 0 18px; }",
  ".readiness-card,.requirements-card { background:#fff; border:1px solid var(--line); border-radius:11px; padding:15px 17px; box-shadow:0 4px 14px rgba(0,69,59,.05); }",
  ".readiness-card h3,.requirements-card h3 { margin:0 0 7px; color:var(--ink); font-size:16px; }",
  ".readiness-card p,.requirements-card>p { margin:0; color:var(--muted); font-size:12px; line-height:1.5; }",
  ".readiness-available { border-left:5px solid #78BE20; }.readiness-missing { border-left:5px solid #DC9637; }",
  ".requirements-card { margin-bottom:18px; padding-bottom:17px; }",
  ".requirements-card>p { margin-bottom:12px; }",
  ".requirements-table-wrap { overflow-x:auto; }",
  ".requirements-table { min-width:1500px; }",
  ".requirements-table code { color:#00453B; background:#E8F2EE; }",
  ".variable-status { display:inline-block; border-radius:999px; padding:3px 8px; font-size:10px; font-weight:750; white-space:nowrap; }",
  ".status-available { background:#E2F0D2; color:#315c00; }.status-partial { background:#FFF7D6; color:#705500; }.status-simulated { background:#FFF0D8; color:#744b00; }.status-missing { background:#FCE0DC; color:#8A2D21; }",
  ".simulation-banner { background:#FFF7E8; border:1px solid #F0D49C; border-left:5px solid var(--gold); border-radius:9px; padding:12px 15px; margin-bottom:18px; color:#654d0c; }",
  ".simulation-banner p { margin:4px 0 0; }",
  ".dictionary-zone,.dictionary-simulated,.dictionary-real { background:#fff; border:1px solid var(--line); border-radius:12px; padding:17px 19px; margin:16px 0; box-shadow:0 4px 14px rgba(0,69,59,.05); }",
  ".dictionary-zone h3 { margin-top:0; }",
  ".dictionary-real { border-left:5px solid var(--lime); }",
  ".dictionary-simulated { border-left:5px solid var(--gold); }",
  ".table-card table { font-size:12px; }",
  ".table-card .shiny-html-output { overflow-x:auto; }",
  ".proposal-evidence-area,.proposal-evidence-toggle { font-size:13px; }",
  ".proposal-evidence-heading strong { font-size:16px; }",
  ".proposal-evidence-field strong,.proposal-evidence-link { font-size:14px; }",
  ".proposal-evidence-field p { font-size:15px; line-height:1.55; }",
  ".research-question-heading p,.literature-bridge p,.section-intro p,.scope-note p { font-size:16px; line-height:1.5; }",
  ".question-label { font-size:13px; }",
  ".research-questions p { font-size:18px; }.research-questions small { font-size:15px; }",
  ".origin-definition { font-size:15px; line-height:1.5; }.origin-chip { font-size:13px; }",
  ".chart-note { font-size:14px; line-height:1.5; }",
  "@media (max-width:900px) { .company-logo{width:190px}.data-readiness-grid,.origin-definitions{grid-template-columns:1fr}.topbar{align-items:flex-start}.topbar-actions{align-items:flex-start} }",
  "@media (max-width:650px) { .topbar{flex-direction:column}.topbar-actions{width:100%;justify-content:space-between}.company-logo{width:210px}.authors-card{right:auto;left:0} }"
), collapse = "\n")

# ==============================================================================
# 07 · CONSTRUCCIÓN Y EJECUCIÓN DE LA APLICACIÓN
# ==============================================================================

datos <- cargar_datos_dashboard(".")
comparacion_dashboard <- construir_comparacion(datos)

ui <- fluidPage(
  # Los estilos vigentes se incluyen desde este script para mantener sincronizado el diseño.
  tags$head(tags$style(HTML(estilos_dashboard))),
  tags$head(tags$script(HTML(
    "Shiny.addCustomMessageHandler('toggle-project', function(x) {
       var node = document.getElementById(x.id);
       if (node) node.disabled = x.disabled;
     });"
  ))),
  div(
    class = "topbar",
    div(
      class = "brand-block",
      span(class = "project-label", "Proyecto 03 · Consultoría Estadística II"),
      h1("De la orden de compra macro a la compra por avance de obra"),
      p("Antecedentes metodológicos y preguntas estadísticas para estudiar el abastecimiento según el avance físico de la obra")
    ),
    div(
      class = "topbar-actions",
      tags$img(class = "company-logo", src = "dashboard-assets/logo_independencia.png", alt = "Constructora e Inmobiliaria Independencia"),
      tags$details(
        class = "authors-menu",
        tags$summary(title = "Ver autores y antecedentes del trabajo", "⋮"),
        div(
          class = "authors-card",
          strong("Autores"),
          p("Martín Elizondo Norambuena"),
          p("Francisca Aravena Garrido"),
          hr(),
          p(strong("Ramo: "), "Consultoría Estadística II"),
          p(strong("Profesor guía: "), "José Zúñiga Núñez"),
          p("Universidad Católica del Maule"),
          p("2026")
        )
      )
    )
  ),
  div(
    class = "app-shell",
    tags$aside(class = "filter-panel",
      filtros_globales_ui("filtros"),
      hr(),
      div(class="model-run-control",
        h3("Modelo estadístico"),
        p(class="filter-help","El método de referencia se elige automáticamente con validación temporal. Los tres métodos se comparan en Resultados · Etapa 03. Proyecto y clasificación no reajustan sus coeficientes."),
        uiOutput("estado_calculo_modelo"))),
    tags$main(
      class = "content-panel",
      uiOutput("estado_preparacion"),
      tabsetPanel(
        id = "seccion",
        tabPanel("1 · Contexto y datos", contexto_ui("contexto")),
        tabPanel("2 · EDA e indicadores", eda_ui("eda")),
        tabPanel("3 · Etapas y métodos", metodologia_final_ui("metodologia")),
        tabPanel("4 · Diagnóstico", diagnostico_ui("diagnostico")),
        tabPanel("5 · Resultados", resultados_ui("resultados"))
      )
    )
  )
)

server <- function(input, output, session) {
  filtros <- filtros_globales_server("filtros", datos$proyectos)
  modelado_cache <- reactiveVal(NULL)
  modelado_error <- reactiveVal(NULL)
  preparar_modelado <- function() {
    if (!is.null(modelado_cache())) return(invisible(TRUE))
    if (!is.null(modelado_error())) return(invisible(FALSE))
    tryCatch({
      withProgress(message = "Preparando la base de análisis", value = 0, {
        resultado <- construir_modelado(datos)
        modelado_cache(resultado)
        incProgress(1, detail = "Base de análisis lista")
      })
      invisible(TRUE)
    }, error = function(e) {
      modelado_error(conditionMessage(e))
      invisible(FALSE)
    })
  }
  modelado_reactivo <- reactive({
    base <- modelado_cache()
    if (is.null(base) && is.null(modelado_error()) &&
        !identical(input$seccion, "1 · Contexto y datos")) {
      preparar_modelado()
      base <- modelado_cache()
    }
    base
  })
  output$estado_preparacion <- renderUI({
    error <- modelado_error()
    if (!is.null(error)) {
      return(div(class="conditional-note", strong("No se pudo preparar la base de análisis."), p(error)))
    }
    if (!is.null(modelado_cache())) {
      return(div(class="model-run-status model-run-success", "Base de análisis preparada; las pestañas están disponibles."))
    }
    if (identical(input$seccion, "1 · Contexto y datos")) return(NULL)
    div(class="model-run-status", "La base de análisis se prepara al abrir una pestaña que la necesita.")
  })
  clave_filtros <- reactive(list(
    escenario=filtros$escenario(),
    clasificacion=filtros$clasificacion(),
    proyecto=filtros$proyecto()
  ))
  evaluacion_eda_reactiva <- reactive({
    base <- modelado_reactivo()
    if (is.null(base)) return(NULL)
    evaluar_eda_temporal(filtrar_por_panel(base, filtros, datos))
  })
  modelos_guardados <- tryCatch(cargar_modelos_guardados_dashboard_v4("."),error=function(e)e)
  modelo_reactivo <- reactive({
    if(inherits(modelos_guardados,"error"))
      return(list(ok=FALSE,mensaje=paste("No se pudieron cargar los resultados:",conditionMessage(modelos_guardados))))
    escenario<-filtros$escenario()
    metodo<-modelos_guardados$modelos[[escenario]]$referencia
    preparar_modelo_guardado_dashboard_v4(modelos_guardados,escenario,metodo,
      etiquetas_predictoras,fuentes_predictoras)
  })
  output$estado_calculo_modelo <- renderUI({
    ruta<-file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4",paste0(filtros$escenario(),".rds"))
    if(file.exists(ruta)) {
      elegido<-readRDS(ruta)$metodo_referencia_validacion
      return(div(class="model-run-status model-run-success",
        paste("Referencia BIC:",sub("AIC","BIC",etiqueta_metodo_modelo_v4(elegido)),
          "· menor RMSE de validación.")))
    }
    div(class="model-run-status","Faltan resultados de selección BIC para este escenario.")
  })
  contexto_server("contexto", datos)
  eda_server("eda", datos, filtros, comparacion_dashboard, modelado_reactivo, evaluacion_eda_reactiva)
  metodologia_final_server("metodologia")
  diagnostico_server("diagnostico", datos, filtros, comparacion_dashboard, modelado_reactivo, modelo_reactivo, evaluacion_eda_reactiva)
  resultados_server("resultados", datos, filtros, comparacion_dashboard, modelado_reactivo, modelo_reactivo)
}

app <- shinyApp(ui, server)
if (interactive() || sys.nframe() == 0) runApp(app, launch.browser = interactive())

# FIN DEL SCRIPT ÚNICO
