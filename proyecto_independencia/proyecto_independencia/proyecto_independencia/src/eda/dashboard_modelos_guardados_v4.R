# Adaptador de resultados estadísticos precalculados para Shiny.
# Lee evidencia guardada; no ejecuta selección ni reajusta regresiones.

etiqueta_metodo_modelo_v4 <- function(x) {
  c(forward="Forward AIC",backward="Backward AIC",stepwise="Stepwise AIC")[[x]]
}

tipo_regresion_modelo_v4 <- function(terminos) {
  if(!length(terminos))"Regresión con intercepto"
  else if(length(terminos)==1L)"Regresión lineal simple"
  else "Regresión lineal múltiple"
}

cargar_modelos_guardados_dashboard_v4 <- function(raiz=".") {
  escenarios<-c("favorable","base","adverso")
  rutas<-file.path(raiz,"outputs/modelado_v4/seleccion_aic_v4",escenarios,"resultados_seleccion.rds")
  faltantes<-rutas[!file.exists(rutas)]
  if(length(faltantes))stop("Faltan resultados precalculados: ",paste(faltantes,collapse=", "))
  modelos<-setNames(lapply(rutas,readRDS),escenarios)
  ruta_sensibilidad<-file.path(raiz,"outputs/modelado_v4/revision_sensibilidad_sin_incremento_v4_v2/resumen.json")
  if(!file.exists(ruta_sensibilidad))stop("Falta la sensibilidad vigente: ",ruta_sensibilidad)
  sensibilidad<-jsonlite::fromJSON(ruta_sensibilidad,simplifyVector=FALSE)
  list(modelos=modelos,sensibilidad=sensibilidad,rutas=c(rutas,ruta_sensibilidad))
}

texto_p_modelo_v4 <- function(p) {
  if(!is.finite(p))"No calculable" else if(p<.001)"p < 0,001" else paste0("p = ",formatC(p,format="f",digits=4,decimal.mark=","))
}

tabla_diagnosticos_modelo_v4 <- function(modelo) {
  d<-modelo$diagnosticos;g<-d$gvif
  vif<-g$VIF_si_1_df[is.finite(g$VIF_si_1_df)]
  max_vif<-if(length(vif))max(vif)else NA_real_
  max_gvif<-if(nrow(g))max(g$GVIF_ajustado,na.rm=TRUE)else NA_real_
  r<-d$temporal$resumen
  interpretar_prueba<-function(p,rechazo,no_rechazo) {
    if(!is.finite(p))"No fue posible calcular la prueba."
    else if(p<.05)paste0("Se rechaza H₀: ",rechazo)
    else paste0("No se rechaza H₀: ",no_rechazo," Esto no demuestra que H₀ sea verdadera.")
  }
  data.frame(
    `Revisión`=c("Forma funcional (RESET; F parcial)","Varianza constante (BP–Koenker)",
      "Normalidad de residuos (Shapiro–Wilk)","Dependencia temporal semanal",
      "Colinealidad (VIF/GVIF)","Observaciones influyentes (Cook)"),
    `Hipótesis nula / referencia`=c(
      "H₀: las potencias añadidas no mejoran el modelo.","H₀: la varianza de los errores es constante.",
      "H₀: los residuos siguen una distribución normal.",
      "Indicador descriptivo; no es una prueba de hipótesis.",
      "Indicador de redundancia; no es una prueba de hipótesis.",
      "4/n es una regla de cribado; no es una prueba de hipótesis."),
    Resultado=c(
      paste0("F = ",formatC(d$reset$estadistico,format="f",digits=2,decimal.mark=","),"; ",texto_p_modelo_v4(d$reset$p)),
      paste0("LM = ",formatC(d$bp$estadistico,format="f",digits=2,decimal.mark=","),"; ",texto_p_modelo_v4(d$bp$p)),
      texto_p_modelo_v4(d$shapiro$p),
      paste0("Mediana r = ",formatC(r$mediana_r,format="f",digits=3,decimal.mark=","),
        "; mediana |r| = ",formatC(r$mediana_abs_r,format="f",digits=3,decimal.mark=",")),
      paste0("Máx. VIF (1 g.l.) = ",if(is.finite(max_vif))formatC(max_vif,format="f",digits=2,decimal.mark=",")else"No aplica",
        "; máx. GVIF ajustado = ",formatC(max_gvif,format="f",digits=2,decimal.mark=",")),
      paste0(d$influencia$n_cook_superior," filas sobre 4/n")),
    Interpretación=c(
      interpretar_prueba(d$reset$p,"hay evidencia de forma funcional incompleta.","RESET no detecta términos adicionales."),
      interpretar_prueba(d$bp$p,"hay evidencia de varianza no constante.","no se detecta evidencia contra la varianza constante."),
      interpretar_prueba(d$shapiro$p,"los residuos se apartan de la normalidad.","no se detecta evidencia contra la normalidad."),
      "Resume residuos de semanas realmente consecutivas dentro de cada serie; no demuestra un patrón operacional real.",
      "Los factores se evalúan como bloques; el umbral de VIF de un grado de libertad no se aplica directamente al GVIF sin ajustar.",
      "Las filas se conservan. Superar 4/n indica inspección, no eliminación automática."),
    check.names=FALSE)
}

tabla_comparacion_metodos_v4 <- function(resultado) {
  metodos<-c("forward","backward","stepwise")
  do.call(rbind,lapply(metodos,function(metodo) {
    id<-unname(resultado$metodo_modelo[metodo]);modelo<-resultado$modelos[[id]]
    ev<-resultado$validacion[[metodo]]$evaluacion
    data.frame(Método=etiqueta_metodo_modelo_v4(metodo),
      `Tipo de regresión`=tipo_regresion_modelo_v4(modelo$terminos),
      Términos=length(modelo$terminos),Coeficientes=modelo$metricas_ajuste$coeficientes,
      `R² ajuste`=modelo$metricas_ajuste$r2,`R² ajustado`=modelo$metricas_ajuste$r2_ajustado,
      AIC=modelo$metricas_ajuste$AIC,BIC=modelo$metricas_ajuste$BIC,
      `RMSE validación`=ev$RMSE,`MAE validación`=ev$MAE,
      `N validación`=ev$n_evaluable,`Respuesta evaluable (%)`=ev$cobertura_respuesta_conocida_pct,
      Referencia=if(metodo==resultado$referencia)"Sí"else"No",check.names=FALSE)
  }))
}

tabla_sensibilidad_dashboard_v4 <- function(cache,escenario) {
  x<-cache$sensibilidad$resultados[[escenario]]$especificaciones
  claves<-c("completo_32","sin_avance_acumulado","sin_avance_ni_presupuesto_periodo","sin_curvas_ni_consumo_previo")
  etiquetas<-c("32 términos, sin avance incremental","También sin avance acumulado",
    "También sin presupuesto del período","También sin consumo previo de 28 días")
  do.call(rbind,lapply(seq_along(claves),function(i) {
    z<-x[[claves[i]]]$respuesta
    data.frame(Comprobación=etiquetas[i],`R² ajustado en ajuste`=z$ajuste$R2_ajustado,
      `RMSE ajuste`=z$ajuste$RMSE,`R² validación`=z$validacion$R2,
      `RMSE validación`=z$validacion$RMSE,`N validación`=z$validacion$n,check.names=FALSE)
  }))
}

preparar_modelo_guardado_dashboard_v4 <- function(cache,escenario,metodo,
                                                    etiquetas_predictoras=NULL,
                                                    fuentes_predictoras=NULL) {
  if(!escenario%in%names(cache$modelos))return(list(ok=FALSE,mensaje="Escenario sin resultados precalculados."))
  if(!metodo%in%c("forward","backward","stepwise"))return(list(ok=FALSE,mensaje="Método de selección no reconocido."))
  r<-cache$modelos[[escenario]];id<-unname(r$metodo_modelo[metodo]);m<-r$modelos[[id]]
  terminos<-m$terminos
  etiqueta<-function(v)if(!is.null(etiquetas_predictoras)&&v%in%names(etiquetas_predictoras))unname(etiquetas_predictoras[v])else v
  fuente<-function(v)if(!is.null(fuentes_predictoras)&&v%in%names(fuentes_predictoras))unname(fuentes_predictoras[v])else"Base analítica integrada"
  seleccion<-if(length(terminos))data.frame(
    Variable=terminos,Descripción=vapply(terminos,etiqueta,character(1)),
    Fuente=vapply(terminos,fuente,character(1)),Método=etiqueta_metodo_modelo_v4(metodo),
    `Bloque completo`=ifelse(terminos%in%names(m$prediccion$xlevels),"Sí","No"),check.names=FALSE
  )else data.frame(Variable="(Intercept)",Descripción="Solo intercepto",Fuente="No aplica",
    Método=etiqueta_metodo_modelo_v4(metodo),`Bloque completo`="No",check.names=FALSE)
  coeficientes<-m$coeficientes
  nombres_se<-setdiff(names(coeficientes),c("termino","estimacion"))
  prueba<-r$prueba_solo_referencia
  tabla_prueba<-data.frame(Método=etiqueta_metodo_modelo_v4(r$referencia),
    RMSE=prueba$RMSE,MAE=prueba$MAE,N=prueba$n_evaluable,
    `Respuesta evaluable (%)`=prueba$cobertura_respuesta_conocida_pct,
    Estado=if(metodo==r$referencia)"Corresponde al método seleccionado"else"Prueba reservada del método de referencia",
    check.names=FALSE)
  list(ok=TRUE,escenario=escenario,metodo=metodo,metodo_final=etiqueta_metodo_modelo_v4(metodo),
    referencia=r$referencia,es_referencia=metodo==r$referencia,modelo_id=id,
    tipo_modelo=tipo_regresion_modelo_v4(terminos),terminos=terminos,formula=m$formula,
    coeficientes=coeficientes,nombres_se=nombres_se,seleccion=seleccion,
    comparacion_modelos=tabla_comparacion_metodos_v4(r),prueba=tabla_prueba,
    diagnosticos_supuestos=tabla_diagnosticos_modelo_v4(m),filas_modelo=m$filas,
    metricas_ajuste=m$metricas_ajuste,grupos=m$robustas$grupos,
    sensibilidad=tabla_sensibilidad_dashboard_v4(cache,escenario),
    n_ajuste=r$n_ajuste,tipos_validacion=r$cobertura_tipos$validacion,
    mensaje="Resultados precalculados y verificados; no se repite la selección al navegar.")
}
