# Seleccion por terminos completos usando el espacio QR del modelo superior.
# No se muestrean observaciones ni se calculan SSE como resta de cantidades enormes.
comprimir_criterio_aic_v4 <- function(X,y,mapa,tol=1e-9,penalizacion=2) {
  if(!is.matrix(X)||!is.numeric(X)||any(!is.finite(X))||any(!is.finite(y))||length(y)!=nrow(X))stop("Matriz y respuesta completas requeridas.")
  n<-nrow(X);p<-ncol(X)
  if(n<=p||!"(Intercept)"%in%colnames(X))stop("Se requiere intercepto y mas filas que columnas.")
  i<-match(colnames(X),mapa$columna)
  if(anyNA(i))stop("No coincide el mapa de columnas.")
  mapa<-mapa[i,,drop=FALSE]
  escalas<-sqrt(colSums(X^2));if(any(escalas==0))stop("Columnas constantes cero en el modelo superior.")
  q<-qr(sweep(X,2,escalas,"/"),tol=tol,LAPACK=FALSE)
  if(q$rank!=p)stop("Resolver dependencias del modelo superior antes de seleccionar.")
  z<-qr.qty(q,as.numeric(y));A<-matrix(0,p,p,dimnames=list(NULL,colnames(X)))
  A[,q$pivot]<-qr.R(q)
  rss_comun<-sum(z[seq.int(p+1L,n)]^2)
  terminos<-unique(mapa$termino[mapa$termino!="(Intercept)"])
  bloques<-setNames(lapply(terminos,function(v)which(mapa$termino==v)),terminos)
  list(A=A,y=z[seq_len(p)],rss_comun=rss_comun,n=n,p=p,escalas=escalas,
    intercepto=which(mapa$termino=="(Intercept)"),terminos=terminos,bloques=bloques,
    cache=new.env(parent=emptyenv()),conteo=new.env(parent=emptyenv()),tol=tol,penalizacion=penalizacion)
}

evaluar_aic_comprimido_v4 <- function(ctx,indices) {
  indices<-sort(unique(as.integer(indices)))
  if(any(indices<1L|indices>length(ctx$terminos)))stop("Indice de termino invalido.")
  clave<-paste0("M",paste(indices,collapse="_"))
  if(exists(clave,envir=ctx$cache,inherits=FALSE))return(get(clave,envir=ctx$cache))
  cols<-sort(c(ctx$intercepto,unlist(ctx$bloques[indices],use.names=FALSE)))
  fit<-lm.fit(ctx$A[,cols,drop=FALSE],ctx$y,tol=ctx$tol)
  if(fit$rank!=length(cols))stop("Submodelo no estimable en el contexto comprimido.")
  rss<-ctx$rss_comun+sum(fit$residuals^2)
  if(!is.finite(rss)||rss<=0)stop("RSS no positivo; AIC gaussiano no regular.")
  aic<-ctx$n*log(rss/ctx$n)+ctx$penalizacion*fit$rank
  r<-list(indices=indices,terminos=ctx$terminos[indices],columnas=cols,
    n=ctx$n,coeficientes=fit$rank,rss=rss,AIC_extract=aic)
  assign(clave,r,envir=ctx$cache);r
}

seleccionar_aic_v4 <- function(ctx,metodo,tolerancia=1e-6,max_pasos=200L) {
  metodo<-match.arg(metodo,c("forward","backward","stepwise"))
  todos<-seq_along(ctx$terminos)
  actual<-evaluar_aic_comprimido_v4(ctx,if(metodo=="backward")todos else integer())
  fila<-function(paso,accion,variable,r) data.frame(paso=paso,accion=accion,variable=variable,
    n=ctx$n,n_terminos=length(r$indices),coeficientes=r$coeficientes,RSS=r$rss,AIC_extract=r$AIC_extract)
  historia<-list(fila(0,"inicio","",actual));convergio<-FALSE
  for(paso in seq_len(max_pasos)) {
    opciones<-list(list(r=actual,accion="sin cambio",variable=""))
    if(metodo%in%c("backward","stepwise"))for(j in actual$indices)opciones[[length(opciones)+1L]]<-
      list(r=evaluar_aic_comprimido_v4(ctx,setdiff(actual$indices,j)),accion="retirar",variable=ctx$terminos[j])
    if(metodo%in%c("forward","stepwise"))for(j in setdiff(todos,actual$indices))opciones[[length(opciones)+1L]]<-
      list(r=evaluar_aic_comprimido_v4(ctx,c(actual$indices,j)),accion="agregar",variable=ctx$terminos[j])
    valores<-vapply(opciones,function(z)z$r$AIC_extract,numeric(1))
    mejor<-opciones[[which.min(valores)]]
    if(actual$AIC_extract-mejor$r$AIC_extract<=tolerancia) {convergio<-TRUE;break}
    actual<-mejor$r;historia[[length(historia)+1L]]<-fila(paso,mejor$accion,mejor$variable,actual)
  }
  list(metodo=metodo,convergio=convergio,final=actual,recorrido=do.call(rbind,historia),
    pasos=length(historia)-1L,modelos_unicos_evaluados=length(ls(ctx$cache,all.names=TRUE)))
}

predecir_con_cobertura_v4 <- function(modelo,datos,respuesta) {
  ok<-rep(TRUE,nrow(datos));nuevos<-list()
  for(v in names(modelo$xlevels)) {
    z<-as.character(datos[[v]]);malo<-is.na(z)|!z%in%modelo$xlevels[[v]]
    nuevos[[v]]<-list(valores=unique(z[malo]),n=sum(malo))
    ok<-ok&!malo
  }
  pred<-rep(NA_real_,nrow(datos))
  if(any(ok))pred[ok]<-as.numeric(predict(modelo,newdata=datos[ok,,drop=FALSE]))
  y<-datos[[respuesta]];conocida<-is.finite(y);evaluable<-conocida&is.finite(pred)
  list(prediccion=pred,respuesta_conocida=conocida,evaluable=evaluable,categorias_nuevas=nuevos,
    n_filas=nrow(datos),n_respuesta_conocida=sum(conocida),n_evaluable=sum(evaluable),
    cobertura_respuesta_conocida_pct=if(any(conocida))100*mean(is.finite(pred[conocida]))else NA_real_,
    RMSE=if(any(evaluable))sqrt(mean((y[evaluable]-pred[evaluable])^2))else NA_real_,
    MAE=if(any(evaluable))mean(abs(y[evaluable]-pred[evaluable]))else NA_real_)
}

comparar_validacion_aic_v4 <- function(resultados,datos,respuesta,tol_empate=1e-8) {
  if(!length(resultados))stop("No hay modelos para comparar.")
  comun<-Reduce(`&`,lapply(resultados,function(z)z$evaluacion$evaluable))
  if(!any(comun))stop("No hay filas evaluables comunes; no elegir referencia con muestras distintas.")
  y<-datos[[respuesta]]
  tabla<-do.call(rbind,lapply(names(resultados),function(m) {
    z<-resultados[[m]];e<-y[comun]-z$evaluacion$prediccion[comun]
    data.frame(metodo=m,n_comun=sum(comun),RMSE_comun=sqrt(mean(e^2)),MAE_comun=mean(abs(e)),
      coeficientes=z$coeficientes,AIC=z$AIC,cobertura_propia_pct=z$evaluacion$cobertura_respuesta_conocida_pct)
  }))
  empatados<-which(tabla$RMSE_comun<=min(tabla$RMSE_comun)+tol_empate)
  orden<-order(tabla$coeficientes[empatados],tabla$AIC[empatados],empatados)
  referencia<-tabla$metodo[empatados[orden[1]]]
  list(tabla=tabla,referencia=referencia,empate_tecnico=length(empatados)>1L,
    metodos_en_empate=tabla$metodo[empatados],filas_comunes=which(comun))
}

# Prediccion desde un objeto ligero guardado: no se requiere reajustar la regresion.
predecir_guardado_aic_v4 <- function(objeto,datos) {
  ok<-rep(TRUE,nrow(datos))
  for(v in names(objeto$xlevels))ok<-ok&!is.na(datos[[v]])&as.character(datos[[v]])%in%objeto$xlevels[[v]]
  pred<-rep(NA_real_,nrow(datos))
  if(any(ok)) {
    tt<-delete.response(terms(as.formula(objeto$formula)))
    mf<-model.frame(tt,data=datos[ok,,drop=FALSE],na.action=na.pass,xlev=objeto$xlevels)
    X<-model.matrix(tt,data=mf,contrasts.arg=objeto$contrastes)
    if(length(setdiff(colnames(X),names(objeto$beta))))stop("No coinciden las columnas de prediccion.")
    pred[ok]<-drop(X%*%objeto$beta[colnames(X)])
  }
  pred
}
