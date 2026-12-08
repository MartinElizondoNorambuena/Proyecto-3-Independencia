# Instrucciones para ejecutar el dashboard

## Carpeta que debe entregarse

Entregar la carpeta raíz completa `proyecto_independencia` que contiene, como mínimo:

```text
proyecto_independencia/
├── dashboard_unico.R
├── data/
│   ├── processed/
│   │   ├── eda_detallado/
│   │   └── eda_simulacion/
│   └── simulated/
├── config/
│   └── simulacion/
└── www/
    └── logo_independencia.png
```

No es necesario ejecutar los scripts de `src/eda` para abrir esta entrega. `dashboard_unico.R` ya contiene todo el código R del dashboard.

## Alternativa 1: abrir el archivo en RStudio

1. Abra `dashboard_unico.R` en RStudio.
2. Presione **Source**.
3. Si falta alguna librería, el script la instalará automáticamente desde CRAN.
4. Se abrirá un selector de carpetas.
5. Seleccione la misma carpeta raíz `proyecto_independencia`, es decir, la que contiene `dashboard_unico.R`, `data`, `config` y `www`.
6. El dashboard se abrirá en el visor de RStudio o en el navegador.

## Alternativa 2: ejecutar utilizando un selector de archivo

Pegue esta instrucción en la consola de RStudio:

```r
source(file.choose(), encoding = "UTF-8")
```

Seleccione `dashboard_unico.R`. Después, en el selector de carpetas, elija la carpeta raíz `proyecto_independencia`.

## Para detener el dashboard

Presione el botón rojo **Stop** de RStudio o la tecla `Esc`.

## Archivos que no deben modificarse

La ejecución del dashboard no modifica `data/raw`. Las bases operacionales simuladas se leen desde `data/simulated` y los resultados descriptivos desde `data/processed`.