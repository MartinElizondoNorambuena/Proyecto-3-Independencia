"""Criterios compartidos por 18, 19 y 24. No altera valores de origen.

Las tolerancias son umbrales de diagnóstico, no aceptación contractual.
El escenario de redondeo supone cantidades a 0,01, dinero a 1 peso y
factor exacto. Compatibilidad con ese escenario no demuestra su causa.
"""
from pathlib import Path
import argparse
import hashlib
import sys
import numpy as np
import pandas as pd

VERSION = "presto-2026-10-v2"
NUMERICAS = ["Cantidad", "Precio Unit. ($)", "Importe ($)",
             "N Viv. (Factor)", "Cantidad Total", "Importe Total ($)"]
FORMULAS = {
    "ct": ("Cantidad Total = Cantidad × N Viv.", "Cantidad Total", "Cantidad", "N Viv. (Factor)", 0.01, "unidad de cada fila"),
    "it": ("Importe Total ($) = Importe ($) × N Viv.", "Importe Total ($)", "Importe ($)", "N Viv. (Factor)", 1.0, "CLP"),
    "i": ("Importe ($) = Cantidad × Precio Unit.", "Importe ($)", "Cantidad", "Precio Unit. ($)", 1.0, "CLP"),
}

def argumentos(descripcion):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=descripcion)
    p.add_argument("--base", type=Path, default=Path(__file__).resolve().parents[2])
    return p.parse_args()

def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def cargar_presto(path):
    df = pd.read_csv(path, dtype=object, encoding="utf-8-sig")
    required = NUMERICAS + ["Tipo", "Familia", "Unidad", "Codigo", "Descripcion",
        "Cod. Partida", "Capitulo", "Capitulos", "Agrupacion", "archivo_origen"]
    missing = set(required) - set(df.columns)
    if missing:
        raise ValueError(f"Faltan columnas: {sorted(missing)}")
    if df.empty:
        raise ValueError("El consolidado no contiene filas")
    for c in NUMERICAS:
        raw = df[c]
        df[c] = pd.to_numeric(raw, errors="coerce")
        invalid = raw.notna() & (df[c].isna() | ~np.isfinite(df[c]))
        if invalid.any():
            raise ValueError(f"{c}: {invalid.sum()} valores no numéricos o no finitos")
    return df

def es_resupre(df):
    return df["Capitulo"].fillna("").astype(str).str.strip().str.upper().eq("RESUPRE")

def porcentaje(n, total):
    return 100 * n / total if total else np.nan

def evaluar(df, clave):
    _, lhs, a, b, tol, _ = FORMULAS[clave]
    calc = df[a] * df[b]
    valido = np.isfinite(df[[lhs, a, b]]).all(axis=1) & np.isfinite(calc)
    diff = df[lhs] - calc
    # Margen exclusivamente numérico para comparaciones en el límite.
    eps = 16 * np.finfo(float).eps * np.maximum(1, np.maximum(df[lhs].abs(), calc.abs()))
    if clave == "ct":
        limite = 0.005 * df[b].abs() + 0.005
        precisiones = {lhs: 0.01, a: 0.01}
    elif clave == "it":
        limite = 0.5 * df[b].abs() + 0.5
        precisiones = {lhs: 1, a: 1}
    else:
        limite = 0.005 * df[b].abs() + 0.5 * df[a].abs() + 0.0025 + 0.5
        precisiones = {lhs: 1, a: 0.01, b: 1}
    precision = valido.copy()
    for col, paso in precisiones.items():
        precision &= np.isclose(df[col] / paso, (df[col] / paso).round(), rtol=0, atol=1e-6)
    return pd.DataFrame({"valido": valido, "calculado": calc, "diff": diff,
        "coincide": valido & (diff.abs() <= tol + eps),
        "difiere": valido & (diff.abs() > tol + eps),
        "limite_redondeo": limite, "escenario_evaluable": precision,
        "compatible_redondeo": precision & (diff.abs() <= limite + eps)})

def resumen_formulas(df):
    rows = []
    for clave, (formula, lhs, a, b, tol, unidad) in FORMULAS.items():
        e = evaluar(df, clave)
        n = int(e.valido.sum())
        ne = int(e.escenario_evaluable.sum())
        rows.append({"clave_formula": clave, "formula": formula,
            "n_total": len(df), "n_validos": n, "n_no_evaluables": len(df)-n,
            "tolerancia_abs": tol, "unidad_tolerancia": unidad,
            "n_coincide": int(e.coincide.sum()), "pct_coincide": round(porcentaje(e.coincide.sum(), n), 3),
            "n_difiere": int(e.difiere.sum()), "diff_max_abs": e.loc[e.valido, "diff"].abs().max(),
            "n_escenario_evaluable": ne, "n_compatible_redondeo": int(e.compatible_redondeo.sum()),
            "pct_compatible_redondeo": round(porcentaje(e.compatible_redondeo.sum(), ne), 3)})
    return pd.DataFrame(rows)

def sensibilidad(df):
    rows = []
    for clave, (formula, lhs, a, b, _, unidad) in FORMULAS.items():
        e = evaluar(df, clave)
        for tol in (0.01, 1.0):
            eps = 16 * np.finfo(float).eps * np.maximum(1, np.maximum(df[lhs].abs(), e.calculado.abs()))
            n = int(e.valido.sum())
            ok = int((e.valido & (e["diff"].abs() <= tol + eps)).sum())
            rows.append({"formula": formula, "tolerancia_abs": tol, "unidad": unidad,
                         "n_validos": n, "n_coincide": ok, "pct_coincide": round(porcentaje(ok,n),3)})
    return pd.DataFrame(rows)

def diagnostico_grupo(df, col):
    e = evaluar(df, "i")
    d = df.assign(_valido=e.valido, _diff=e["diff"].abs(), _desvio=e.difiere)
    g = d.groupby(col, dropna=False).agg(filas=(col,"size"), n_validos=("_valido","sum"),
        con_desvio=("_desvio","sum"), desvio_medio=("_diff","mean"), desvio_max=("_diff","max")).reset_index()
    g["pct_desvio"] = 100 * g.con_desvio / g.n_validos.replace(0, np.nan)
    return g.sort_values("pct_desvio", ascending=False)
