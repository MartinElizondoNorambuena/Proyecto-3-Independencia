# Tratamientos predefinidos en ajuste y comparacion en validacion temporal.
# No usa la particion de prueba.
version_lib <- paste(R.version$major,strsplit(R.version$minor,"[.]")[[1]][1],sep=".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"),"AppData","Local","R","win-library",version_lib)
if(dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario,.libPaths())))
if(!requireNamespace("jsonlite",quietly=TRUE)) stop("Se requiere jsonlite.")
source("src/eda/diagnostico_provisional_v4.R",encoding="UTF-8")
destino <- "outputs/modelado_v4/tratamiento_supuestos_bic_v4"
dir.create(destino,recursive=TRUE,showWarnings=FALSE)
cfg <- jsonlite::fromJSON("config/modelado/diagnostico_provisional_v4.json")
medir <- function(y,p) {
  ok <- is.finite(y)&is.finite(p)
  e <- y[ok]-p[ok]
  c(N=sum(ok),RMSE=sqrt(mean(e^2)),MAE=mean(abs(e)),fuera_0_100=sum(p[ok]<0|p[ok]>100))
}
robustez <- function(fit,datos) {
  X <- model.matrix(fit); e <- residuals(fit); n <- nrow(X); p <- ncol(X)
  h <- hatvalues(fit); A <- chol2inv(chol(crossprod(X)))
  score <- X*as.numeric(e/pmax(1-h,1e-8))
  hc3 <- sqrt(pmax(diag(A%*%crossprod(score)%*%A),0))
  id <- interaction(datos$proyecto_id,datos$actividad_id,datos$material_id,
    datos$unidad_material,drop=TRUE)
  G <- nlevels(id)
  suma <- rowsum(X*as.numeric(e),id,reorder=FALSE)
  V <- (G/(G-1))*((n-1)/(n-p))*A%*%crossprod(suma)%*%A
  data.frame(termino=names(coef(fit)),beta=unname(coef(fit)),
    EE_usual=sqrt(diag(vcov(fit))),EE_HC3=hc3,
    EE_agrupado_serie=sqrt(pmax(diag(V),0)))
}
salidas <- list()
for(esc in c("base","favorable","adverso")) {
  x <- readRDS(file.path("outputs/modelado_v4/matriz_anticipatoria_v4",paste0(esc,".rds")))
  s <- readRDS(file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4",paste0(esc,".rds")))
  terminos <- s$modelos[[s$metodo_referencia_validacion]]$terminos
  aj <- x$ajuste; va <- x$validacion; yv <- va[[x$respuesta]]
  f <- reformulate(terminos,response=x$respuesta)
  lineal <- lm(f,data=aj)
  # Un unico cambio de forma definido antes de ver validacion: spline natural
  # para tiempo desde inicio de actividad, si BIC lo retuvo.
  curva <- if("dias_desde_inicio_actividad"%in%terminos)
    reformulate(c(setdiff(terminos,"dias_desde_inicio_actividad"),
      "splines::ns(dias_desde_inicio_actividad, df=3)"),response=x$respuesta) else f
  flexible <- lm(curva,data=aj)
  aj$proporcion_respuesta <- aj[[x$respuesta]]/100
  fraccional <- glm(reformulate(terminos,response="proporcion_respuesta"),
    family=quasibinomial(link="logit"),data=aj)
  pred <- list(lineal=as.numeric(predict(lineal,newdata=va)),
    flexible=as.numeric(predict(flexible,newdata=va)),
    fraccional=100*as.numeric(predict(fraccional,newdata=va,type="response")))
  tabla <- do.call(rbind,lapply(names(pred),function(nombre) {
    data.frame(escenario=esc,modelo=nombre,t(medir(yv,pred[[nombre]])),row.names=NULL)
  }))
  diag_lin <- diagnosticar_provisional_v4(lineal,x$ajuste,cfg)
  diag_flex <- diagnosticar_provisional_v4(flexible,x$ajuste,cfg)
  rb <- robustez(lineal,x$ajuste)
  diag_tabla <- data.frame(escenario=esc,modelo=c("lineal","flexible"),
    p_RESET=c(diag_lin$reset$p,diag_flex$reset$p),
    p_BP=c(diag_lin$bp$p,diag_flex$bp$p),
    p_Shapiro=c(diag_lin$shapiro$p,diag_flex$shapiro$p),
    mediana_abs_r_semanal=c(diag_lin$temporal$resumen$mediana_abs_r,diag_flex$temporal$resumen$mediana_abs_r))
  saveRDS(list(escenario=esc,terminos=terminos,validacion=tabla,
    diagnosticos=diag_tabla,errores_estandar=rb,
    n_series_agrupadas=length(unique(interaction(x$ajuste$proyecto_id,x$ajuste$actividad_id,
      x$ajuste$material_id,x$ajuste$unidad_material,drop=TRUE))),
    prueba_consultada=FALSE),file.path(destino,paste0(esc,".rds")))
  salidas[[esc]] <- tabla
  cat(esc,": ",paste(paste(tabla$modelo,round(tabla$RMSE,3)),collapse="; "),"\n",sep="")
}
write.csv(do.call(rbind,salidas),file.path(destino,"comparacion_validacion.csv"),row.names=FALSE)
cat("OK: tratamientos BIC comparados en validacion; prueba no consultada.\n")
