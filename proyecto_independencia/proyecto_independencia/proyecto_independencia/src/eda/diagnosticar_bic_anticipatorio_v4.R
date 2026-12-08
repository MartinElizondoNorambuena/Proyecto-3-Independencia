# Diagnosticos BIC de la muestra de ajuste. No consulta la prueba final.
version_lib <- paste(R.version$major,strsplit(R.version$minor,"[.]")[[1]][1],sep=".")
lib_usuario <- file.path(Sys.getenv("USERPROFILE"),"AppData","Local","R","win-library",version_lib)
if(dir.exists(lib_usuario)) .libPaths(unique(c(lib_usuario,.libPaths())))
if(!requireNamespace("jsonlite",quietly=TRUE)) stop("Se requiere jsonlite.")
source("src/eda/diagnostico_provisional_v4.R",encoding="UTF-8")
cfg <- jsonlite::fromJSON("config/modelado/diagnostico_provisional_v4.json")
destino <- "outputs/modelado_v4/diagnosticos_bic_anticipatorios_v4"
dir.create(destino,recursive=TRUE,showWarnings=FALSE)
for(esc in c("base","favorable","adverso")) {
  x <- readRDS(file.path("outputs/modelado_v4/matriz_anticipatoria_v4",paste0(esc,".rds")))
  s <- readRDS(file.path("outputs/modelado_v4/seleccion_bic_anticipatoria_v4",paste0(esc,".rds")))
  m <- s$modelos[[s$metodo_referencia_validacion]]
  fit <- lm(reformulate(m$terminos,response=x$respuesta),data=x$ajuste)
  d <- diagnosticar_provisional_v4(fit,x$ajuste,cfg)
  saveRDS(list(escenario=esc,metodo=s$metodo_referencia_validacion,criterio="BIC",
    metricas=list(n_ajuste=nrow(x$ajuste),r2_ajustado=summary(fit)$adj.r.squared),
    diagnosticos=d),file.path(destino,paste0(esc,".rds")))
  indices <- unique(round(seq(1,nobs(fit),length.out=min(6000L,nobs(fit)))))
  saveRDS(data.frame(ajustado=fitted(fit)[indices],residuo=residuals(fit)[indices]),
    file.path(destino,paste0("grafico_residuos_",esc,".rds")))
  cat(esc,": p RESET ",format.pval(d$reset$p),"; p BP ",format.pval(d$bp$p),
    "; max GVIF ajustado ",round(max(d$gvif$GVIF_ajustado),2),"\n",sep="")
}
