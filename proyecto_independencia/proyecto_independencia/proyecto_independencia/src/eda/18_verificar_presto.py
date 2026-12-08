"""
Verifica la calidad del consolidado Presto antes del EDA.

Chequeos:
  1. Estructura general (shape, columnas, tipos)
  2. Nulos por columna
  3. Duplicados por llave (archivo_origen + Cod. Partida + Codigo)
  4. Consistencia de columnas derivadas
  5. Filas sospechosas (Cantidad=0, valores negativos, NaN en claves)
  6. Distribuciones de categóricas clave

Entrada:
  - data/interim/eda/presto_consolidado.csv

Salidas:
  - data/interim/eda/verificacion_presto_nulos.csv
  - data/interim/eda/verificacion_presto_duplicados.csv
  - data/interim/eda/verificacion_presto_derivadas.csv
  - data/interim/eda/verificacion_presto_sospechosas.csv
"""
from pathlib import Path
import pandas as pd
import numpy as np
from presto_criterios import argumentos, cargar_presto, resumen_formulas

BASE = Path(__file__).resolve().parents[2]
IN_DIR = BASE / "data" / "interim" / "eda"
IN_CSV = IN_DIR / "presto_consolidado.csv"

# Los criterios de diagnóstico están centralizados en presto_criterios.py.


def sep(titulo: str):
    print("\n" + "=" * 100)
    print(titulo)
    print("=" * 100)


def main():
    if not IN_CSV.exists():
        raise FileNotFoundError(IN_CSV)

    df = cargar_presto(IN_CSV)
    n = len(df)

    # ------------------------------------------------------------
    # 1. ESTRUCTURA GENERAL
    # ------------------------------------------------------------
    sep("1. ESTRUCTURA GENERAL")
    print(f"Filas     : {n:,}")
    print(f"Columnas  : {len(df.columns)}")
    print(f"\nColumnas:")
    for c in df.columns:
        print(f"   • {c}")

    # Convertir columnas numéricas
    num_cols = ["Cantidad", "Precio Unit. ($)", "Importe ($)",
                "N Viv. (Factor)", "Cantidad Total", "Importe Total ($)"]
    for c in num_cols:
        if c in df.columns:
            df[c] = pd.to_numeric(df[c], errors="coerce")

    print(f"\nTipos detectados en columnas numéricas:")
    for c in num_cols:
        if c in df.columns:
            n_nan = df[c].isna().sum()
            print(f"   • {c:<22} numérica | NaN: {n_nan:,}")

    # ------------------------------------------------------------
    # 2. NULOS POR COLUMNA
    # ------------------------------------------------------------
    sep("2. NULOS POR COLUMNA")
    nulos = pd.DataFrame({
        "columna": df.columns,
        "no_nulos": [df[c].notna().sum() for c in df.columns],
        "nulos": [df[c].isna().sum() for c in df.columns],
    })
    nulos["pct_nulos"] = (100 * nulos["nulos"] / n).round(2)
    nulos = nulos.sort_values("nulos", ascending=False).reset_index(drop=True)

    for _, r in nulos.iterrows():
        flag = "⚠" if r["pct_nulos"] > 5 else " "
        print(f" {flag} {r['columna']:<22} nulos: {r['nulos']:>7,}  ({r['pct_nulos']:>6.2f}%)")

    nulos.to_csv(IN_DIR / "verificacion_presto_nulos.csv",
                 index=False, encoding="utf-8-sig")

    # ------------------------------------------------------------
    # 3. DUPLICADOS POR LLAVE
    # ------------------------------------------------------------
    sep("3. DUPLICADOS POR LLAVE")
    llave = ["archivo_origen", "Cod. Partida", "Codigo"]
    llave_ok = all(c in df.columns for c in llave)

    if llave_ok:
        dup = df[df.duplicated(subset=llave, keep=False)].copy()
        n_dup_filas = len(dup)
        n_dup_grupos = dup.groupby(llave, dropna=False).ngroups if n_dup_filas > 0 else 0

        print(f"Llave usada: {llave}")
        print(f"Filas duplicadas (todas las ocurrencias) : {n_dup_filas:,}")
        print(f"Grupos con duplicados                    : {n_dup_grupos:,}")

        if n_dup_filas > 0:
            dup_resumen = (
                dup.groupby(llave, dropna=False)
                .size()
                .reset_index(name="n_ocurrencias")
                .sort_values("n_ocurrencias", ascending=False)
            )
            print(f"\nTop 10 grupos duplicados:")
            print(dup_resumen.head(10).to_string(index=False))
            dup_resumen.to_csv(IN_DIR / "verificacion_presto_duplicados.csv",
                               index=False, encoding="utf-8-sig")
        else:
            print("✅ Sin duplicados por llave.")
            pd.DataFrame(columns=llave + ["n_ocurrencias"]).to_csv(
                IN_DIR / "verificacion_presto_duplicados.csv",
                index=False, encoding="utf-8-sig")
    else:
        print(f"⚠ Faltan columnas de la llave: {llave}")

    # ------------------------------------------------------------
    # 4. CONSISTENCIA DE DERIVADAS
    # ------------------------------------------------------------
    sep("4. CONSISTENCIA DE DERIVADAS")

    derivadas = resumen_formulas(df)
    derivadas.to_csv(IN_DIR / "verificacion_presto_derivadas.csv", index=False, encoding="utf-8-sig")
    print(derivadas.to_string(index=False))
    print("Umbrales diagnósticos: cantidades 0,01; importes 1 CLP. El escenario de redondeo no prueba la causa.")

    # ------------------------------------------------------------
    # 5. FILAS SOSPECHOSAS
    # ------------------------------------------------------------
    sep("5. FILAS SOSPECHOSAS")

    sospechosas = []

    if "Cantidad" in df.columns:
        m = df["Cantidad"] == 0
        print(f"   • Cantidad = 0            : {m.sum():,}")
        if m.any():
            sospechosas.append(df[m].assign(_motivo="Cantidad=0"))

    for c in num_cols:
        if c in df.columns:
            m = df[c] < 0
            if m.any():
                print(f"   • {c} < 0: {m.sum():,}")
                sospechosas.append(df[m].assign(_motivo=f"{c}<0"))

    for c in ["Codigo", "Cod. Partida", "Descripcion"]:
        if c in df.columns:
            m = df[c].isna() | (df[c].astype(str).str.strip() == "")
            print(f"   • {c} vacío/nulo        : {m.sum():,}")
            if m.any():
                sospechosas.append(df[m].assign(_motivo=f"{c}_vacio"))

    if sospechosas:
        sosp = pd.concat(sospechosas, ignore_index=True)
        sosp = sosp.drop_duplicates()
        print(f"\n   Registros distintos de fila y motivo: {len(sosp):,}")
        sosp.to_csv(IN_DIR / "verificacion_presto_sospechosas.csv",
                    index=False, encoding="utf-8-sig")
    else:
        print("\n   ✅ Sin filas sospechosas.")
        pd.DataFrame(columns=list(df.columns) + ["_motivo"]).to_csv(IN_DIR / "verificacion_presto_sospechosas.csv",
                              index=False, encoding="utf-8-sig")

    # ------------------------------------------------------------
    # 6. DISTRIBUCIONES CLAVE
    # ------------------------------------------------------------
    sep("6. DISTRIBUCIONES DE CATEGÓRICAS CLAVE")

    for c in ["Tipo", "Capitulo", "Unidad"]:
        if c in df.columns:
            print(f"\n   {c}:")
            vc = df[c].value_counts(dropna=False).head(15)
            for val, n_val in vc.items():
                print(f"      {str(val):<45} {n_val:>7,}")

    # N Viv por archivo (chequeo de factor)
    if "N Viv. (Factor)" in df.columns and "archivo_origen" in df.columns:
        print(f"\n   N Viv. (Factor) por archivo (valores únicos):")
        g = df.groupby("archivo_origen")["N Viv. (Factor)"].agg(
            lambda x: sorted(x.dropna().unique().tolist())
        )
        for arch, vals in g.items():
            print(f"      {arch[:55]:<55} {vals}")

    sep("✅ VERIFICACIÓN COMPLETA")
    print(f"\n💾 Reportes guardados en: {IN_DIR}")


if __name__ == "__main__":
    main()