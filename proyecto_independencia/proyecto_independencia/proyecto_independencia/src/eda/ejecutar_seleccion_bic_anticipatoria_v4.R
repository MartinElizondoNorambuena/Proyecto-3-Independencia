# Seleccion BIC sobre las mismas matrices y filas usadas por AIC.
# La prueba temporal no interviene en esta seleccion ni comparacion.
source("src/eda/seleccion_aic_v4.R",encoding="UTF-8")
entrada <- "outputs/modelado_v4/matriz_anticipatoria_v4"
salida <- "outputs/modelado_v4/seleccion_bic_anticipatoria_v4"
if(dir.exists(salida) && length(list.files(salida))) stop("La salida BIC ya existe; se preserva la evidencia.")
dir.create(salida,recursive=TRUE,showWarnings=FALSE)
metodos <- c("forward","backward","stepwise")
for(esc in c("base","favorable","adverso")) {
  x <- readRDS(file.path(entrada,paste0(esc,".rds")))
  X <- x$matriz_ajuste; Xv <- x$matriz_validacion
  y <- as.numeric(x$ajuste[[x$respuesta]])
  yv <- as.numeric(x$validacion[[x$respuesta]])
  mapa <- data.frame(columna=colnames(X),termino=c("(Intercept)",attr(terms(x$formula),"term.labels"))[attr(X,"assign")+1L])
  ctx <- comprimir_criterio_aic_v4(X,y,mapa,penalizacion=log(nrow(X)))
  modelos <- list(); comparacion <- list()
  for(metodo in metodos) {
    s <- seleccionar_aic_v4(ctx,metodo,tolerancia=1e-6,max_pasos=200L)
    if(!s$convergio) stop("BIC no convergio en ",esc," / ",metodo)
    cols <- sort(c(ctx$intercepto,unlist(ctx$bloques[s$final$indices],use.names=FALSE)))
    fit <- lm.fit(X[,cols,drop=FALSE],y)
    b <- fit$coefficients; names(b) <- colnames(X)[cols]
    pred <- as.vector(Xv[,cols,drop=FALSE] %*% b)
    ok <- is.finite(yv) & is.finite(pred)
    error <- yv[ok]-pred[ok]
    rss <- sum(fit$residuals^2); n <- length(y); p <- fit$rank
    modelos[[metodo]] <- list(metodo=metodo,terminos=s$final$terminos,beta=b,
      n_terminos=length(s$final$terminos),n_coeficientes=p,
      BIC=n*log(rss/n)+log(n)*p,AIC=n*log(rss/n)+2*p,
      RMSE_validacion=sqrt(mean(error^2)),MAE_validacion=mean(abs(error)),
      N_validacion=sum(ok),filas_validacion=nrow(Xv),recorrido=s$recorrido)
    comparacion[[metodo]] <- data.frame(escenario=esc,metodo=metodo,
      terminos=length(s$final$terminos),coeficientes=p,
      BIC=modelos[[metodo]]$BIC,RMSE_validacion=modelos[[metodo]]$RMSE_validacion,
      MAE_validacion=modelos[[metodo]]$MAE_validacion,N_validacion=sum(ok),
      filas_validacion=nrow(Xv))
    cat(esc,metodo,": ",length(s$final$terminos)," terminos; ",p,
      " coeficientes; RMSE validacion ",round(sqrt(mean(error^2)),3),"\n",sep="")
  }
  tabla <- do.call(rbind,comparacion)
  referencia <- tabla$metodo[order(tabla$RMSE_validacion,tabla$coeficientes,tabla$BIC)][1]
  saveRDS(list(escenario=esc,criterio="BIC",terminos_candidatos=x$terminos,
    modelos=modelos,comparacion_validacion=tabla,metodo_referencia_validacion=referencia,
    prueba_consultada=FALSE),file.path(salida,paste0(esc,".rds")))
}
res <- do.call(rbind,lapply(c("base","favorable","adverso"),function(e)readRDS(file.path(salida,paste0(e,".rds")))$comparacion_validacion))
write.csv(res,file.path(salida,"comparacion_validacion.csv"),row.names=FALSE)
cat("OK: BIC ejecutado en tres escenarios con validacion temporal; prueba no consultada.\n")
