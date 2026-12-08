"""EDA descriptivo de las bases sintéticas.

Genera diagnósticos, tablas y figuras reproducibles. No ajusta modelos ni
presenta los escenarios como evidencia observada de la empresa.
"""
from pathlib import Path
import json
import math

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
INPUT = ROOT / "data" / "simulated"
OUTPUT = ROOT / "data" / "processed" / "eda_simulacion"
REPORT = ROOT / "reports" / "eda_simulacion"
FIGURES = REPORT / "figures"

SCENARIOS = ["favorable", "base", "adverso"]
FILES = ["avance_obra", "ordenes_compra", "recepciones", "movimientos_bodega", "consumo_analitico"]

KEYS = {
    "maestro_presupuesto": ["proyecto_id", "actividad_id", "material_id", "unidad_material"],
    "programacion_obra": ["actividad_id"],
    "avance_obra": ["escenario_id", "actividad_id", "fecha_corte"],
    "ordenes_compra": ["escenario_id", "orden_id", "linea_id"],
    "recepciones": ["escenario_id", "recepcion_id"],
    "movimientos_bodega": ["escenario_id", "movimiento_id"],
    "consumo_analitico": ["escenario_id", "proyecto_id", "material_id", "actividad_id", "unidad_material", "periodo"],
}

NUMERIC = {
    "maestro_presupuesto": ["cantidad_referencia", "precio_unitario_referencia", "importe_referencia"],
    "programacion_obra": ["duracion_plan_dias", "peso_actividad"],
    "avance_obra": ["avance_programado_pct", "avance_observado_pct", "retraso_simulado_dias"],
    "ordenes_compra": ["cantidad_ordenada", "precio_unitario_compra", "valor_orden"],
    "recepciones": ["cantidad_recibida", "lead_time_dias"],
    "movimientos_bodega": ["cantidad_movimiento", "saldo_stock"],
    "consumo_analitico": ["cantidad_presupuestada_periodo", "cantidad_comprada_periodo", "cantidad_observada_proxy_periodo", "cobertura_consumo_pct"],
}


def load():
    manifest = json.loads((INPUT / "manifest.json").read_text(encoding="utf-8"))
    data = {
        "maestro_presupuesto": pd.read_csv(INPUT / "maestro_presupuesto.csv"),
        "programacion_obra": pd.read_csv(INPUT / "programacion_obra.csv"),
    }
    for name in FILES:
        frames = [pd.read_csv(INPUT / scenario / f"{name}.csv") for scenario in SCENARIOS]
        data[name] = pd.concat(frames, ignore_index=True)
    for name, columns in NUMERIC.items():
        for column in columns:
            data[name][column] = pd.to_numeric(data[name][column], errors="coerce")
    for name, columns in {
        "programacion_obra": ["fecha_inicio_plan", "fecha_fin_plan"],
        "avance_obra": ["fecha_corte"],
        "ordenes_compra": ["fecha_orden", "fecha_comprometida"],
        "recepciones": ["fecha_recepcion"],
        "movimientos_bodega": ["fecha_movimiento"],
        "consumo_analitico": ["periodo"],
    }.items():
        for column in columns:
            data[name][column] = pd.to_datetime(data[name][column], errors="coerce")
    return manifest, data


def inventory(data):
    rows = []
    for name, df in data.items():
        if "escenario_id" in df:
            for scenario, part in df.groupby("escenario_id", dropna=False):
                rows.append({"base": name, "escenario": scenario, "filas": len(part), "columnas": len(part.columns)})
        else:
            rows.append({"base": name, "escenario": "comun", "filas": len(df), "columnas": len(df.columns)})
    return pd.DataFrame(rows)


def quality(data):
    duplicates, nulls = [], []
    for name, df in data.items():
        keys = KEYS[name]
        duplicates.append({
            "base": name, "filas": len(df), "llave": " + ".join(keys),
            "filas_duplicadas": int(df.duplicated(keys, keep=False).sum()),
            "grupos_duplicados": int(df[df.duplicated(keys, keep=False)].groupby(keys, dropna=False).ngroups)
            if df.duplicated(keys, keep=False).any() else 0,
        })
        for column in df.columns:
            missing = int(df[column].isna().sum())
            nulls.append({"base": name, "columna": column, "nulos": missing,
                          "pct_nulos": round(100 * missing / len(df), 3) if len(df) else 0,
                          "es_clave": column in keys})
    checks = []

    def check(name, value, expected, detail):
        checks.append({"control": name, "resultado": float(value), "esperado": expected,
                       "estado": "OK" if value == 0 else "REVISAR", "detalle": detail})

    progress = data["avance_obra"].sort_values(["escenario_id", "actividad_id", "fecha_corte"])
    check("avance_fuera_0_100", ((progress["avance_programado_pct"] < 0) | (progress["avance_programado_pct"] > 100) |
                                  (progress["avance_observado_pct"] < 0) | (progress["avance_observado_pct"] > 100)).sum(),
          "0", "Porcentajes planificados u observados fuera del dominio.")
    diffs = progress.groupby(["escenario_id", "actividad_id"])[["avance_programado_pct", "avance_observado_pct"]].diff()
    check("avance_no_monotono", (diffs < -1e-9).any(axis=1).sum(), "0", "Descensos dentro de una actividad.")
    orders, receipts = data["ordenes_compra"], data["recepciones"]
    check("fecha_comprometida_antes_orden", (orders["fecha_comprometida"] < orders["fecha_orden"]).sum(), "0", "Secuencia temporal de compra.")
    joined = receipts.merge(orders[["escenario_id", "orden_id", "linea_id", "fecha_orden"]],
                            on=["escenario_id", "orden_id", "linea_id"], how="left")
    check("recepcion_antes_orden", (joined["fecha_recepcion"] < joined["fecha_orden"]).sum(), "0", "Secuencia orden-recepción.")
    check("stock_negativo", (data["movimientos_bodega"]["saldo_stock"] < -1e-8).sum(), "0", "Saldo reconstruido.")
    check("cantidades_no_positivas_orden", (orders["cantidad_ordenada"] <= 0).sum(), "0", "Cantidad ordenada.")
    check("cantidades_no_positivas_recepcion", (receipts["cantidad_recibida"] <= 0).sum(), "0", "Cantidad recibida.")
    return pd.DataFrame(duplicates), pd.DataFrame(nulls), pd.DataFrame(checks)


def distributions(data):
    rows = []
    for name, columns in NUMERIC.items():
        df = data[name]
        groups = df.groupby("escenario_id") if "escenario_id" in df else [("comun", df)]
        for scenario, part in groups:
            for column in columns:
                values = part[column].dropna()
                rows.append({
                    "base": name, "escenario": scenario, "variable": column, "n": len(values),
                    "media": values.mean(), "desv_est": values.std(), "min": values.min(),
                    "p25": values.quantile(.25), "mediana": values.median(), "p75": values.quantile(.75),
                    "p90": values.quantile(.90), "max": values.max(), "ceros": int((values == 0).sum())
                })
    return pd.DataFrame(rows).round(4)


def traceability(data):
    rows = []
    budget, schedule = data["maestro_presupuesto"], data["programacion_obra"]
    for scenario in SCENARIOS:
        progress = data["avance_obra"].query("escenario_id == @scenario")
        orders = data["ordenes_compra"].query("escenario_id == @scenario")
        receipts = data["recepciones"].query("escenario_id == @scenario")
        movements = data["movimientos_bodega"].query("escenario_id == @scenario")
        consumption = data["consumo_analitico"].query("escenario_id == @scenario")
        receipt_keys = set(zip(receipts["orden_id"], receipts["linea_id"]))
        order_keys = list(zip(orders["orden_id"], orders["linea_id"]))
        movement_receipts = set(movements.loc[movements["recepcion_id"].notna(), "recepcion_id"])
        proxy_exits = movements.query("tipo_movimiento == 'salida'")
        rows.append({
            "escenario": scenario,
            "actividades_con_avance_pct": 100 * progress["actividad_id"].nunique() / schedule["actividad_id"].nunique(),
            "flujos_presupuesto_con_orden_pct": 100 * orders[["proyecto_id", "actividad_id", "material_id", "unidad_material"]].drop_duplicates().shape[0] / len(budget),
            "ordenes_con_recepcion_pct": 100 * sum(key in receipt_keys for key in order_keys) / len(order_keys),
            "recepciones_con_entrada_pct": 100 * receipts["recepcion_id"].isin(movement_receipts).mean(),
            "salidas_vinculadas_actividad_pct": 100 * proxy_exits["actividad_id"].notna().mean(),
            "cobertura_consumo_media_pct": consumption.loc[consumption["cantidad_observada_proxy_periodo"] > 0, "cobertura_consumo_pct"].mean(),
        })
    return pd.DataFrame(rows).round(3)


def scenario_summary(data):
    rows = []
    for scenario in SCENARIOS:
        p = data["avance_obra"].query("escenario_id == @scenario")
        o = data["ordenes_compra"].query("escenario_id == @scenario")
        r = data["recepciones"].query("escenario_id == @scenario")
        m = data["movimientos_bodega"].query("escenario_id == @scenario")
        c = data["consumo_analitico"].query("escenario_id == @scenario")
        rows.append({
            "escenario": scenario, "proyectos": o["proyecto_id"].nunique(), "materiales": o["material_id"].nunique(),
            "valor_compras_clp": o["valor_orden"].sum(), "cantidad_comprada": o["cantidad_ordenada"].sum(),
            "lead_time_medio_dias": r["lead_time_dias"].mean(), "lead_time_p90_dias": r["lead_time_dias"].quantile(.9),
            "recepciones_parciales_pct": 100 * r["entrega_parcial"].astype(str).str.lower().eq("true").mean(),
            "retraso_avance_medio_dias": p.groupby("actividad_id")["retraso_simulado_dias"].first().mean(),
            "retraso_avance_max_dias": p["retraso_simulado_dias"].max(), "stock_minimo": m["saldo_stock"].min(),
            "cantidad_presupuestada": c["cantidad_presupuestada_periodo"].sum(),
            "cantidad_consumo_proxy": c["cantidad_observada_proxy_periodo"].sum(),
        })
    return pd.DataFrame(rows).round(3)


def comparisons(data):
    c = data["consumo_analitico"]
    keys = ["escenario_id", "proyecto_id", "material_id", "unidad_material"]
    result = c.groupby(keys, as_index=False).agg(
        cantidad_presupuestada=("cantidad_presupuestada_periodo", "sum"),
        cantidad_comprada=("cantidad_comprada_periodo", "sum"),
        cantidad_consumo_proxy=("cantidad_observada_proxy_periodo", "sum"),
    )
    result["diferencia_compra_presupuesto"] = result["cantidad_comprada"] - result["cantidad_presupuestada"]
    result["diferencia_proxy_presupuesto"] = result["cantidad_consumo_proxy"] - result["cantidad_presupuestada"]
    result["ratio_compra_presupuesto"] = np.where(result["cantidad_presupuestada"] > 0, result["cantidad_comprada"] / result["cantidad_presupuestada"], np.nan)
    result["ratio_proxy_presupuesto"] = np.where(result["cantidad_presupuestada"] > 0, result["cantidad_consumo_proxy"] / result["cantidad_presupuestada"], np.nan)
    return result.round(6)


def progress_consumption(data):
    progress = data["avance_obra"].merge(
        data["programacion_obra"][["actividad_id", "peso_actividad"]],
        on="actividad_id", how="left",
    )
    project_series = []
    for (scenario, project), project_data in progress.groupby(["escenario_id", "proyecto_id"]):
        dates = pd.DatetimeIndex(sorted(project_data["fecha_corte"].unique()))
        activity_series = []
        for activity_id, activity in project_data.groupby("actividad_id"):
            activity = activity.sort_values("fecha_corte").drop_duplicates("fecha_corte", keep="last")
            indexed = activity.set_index("fecha_corte")
            filled = indexed[["avance_programado_pct", "avance_observado_pct"]].reindex(dates).ffill().fillna(0)
            filled["peso_actividad"] = activity["peso_actividad"].iloc[0]
            filled["actividad_id"] = activity_id
            activity_series.append(filled.reset_index(names="fecha_corte"))
        complete = pd.concat(activity_series, ignore_index=True)
        complete["plan_ponderado"] = complete["avance_programado_pct"] * complete["peso_actividad"]
        complete["observado_ponderado"] = complete["avance_observado_pct"] * complete["peso_actividad"]
        consolidated = complete.groupby("fecha_corte", as_index=False).agg(
            avance_programado_pct=("plan_ponderado", "sum"),
            avance_observado_pct=("observado_ponderado", "sum"),
        )
        consolidated["escenario_id"] = scenario
        consolidated["proyecto_id"] = project
        project_series.append(consolidated)
    project_progress = pd.concat(project_series, ignore_index=True)
    c = data["consumo_analitico"].groupby(["escenario_id", "proyecto_id", "periodo"], as_index=False).agg(
        cantidad_presupuestada_periodo=("cantidad_presupuestada_periodo", "sum"),
        cantidad_comprada_periodo=("cantidad_comprada_periodo", "sum"),
        cantidad_consumo_proxy_periodo=("cantidad_observada_proxy_periodo", "sum"))
    merged = project_progress.merge(c, left_on=["escenario_id", "proyecto_id", "fecha_corte"],
                                    right_on=["escenario_id", "proyecto_id", "periodo"], how="outer")
    merged["fecha"] = merged["fecha_corte"].fillna(merged["periodo"])
    for column in ["avance_programado_pct", "avance_observado_pct"]:
        merged[column] = merged.groupby(["escenario_id", "proyecto_id"])[column].ffill().fillna(0)
    for column in ["cantidad_presupuestada_periodo", "cantidad_comprada_periodo", "cantidad_consumo_proxy_periodo"]:
        merged[column] = merged[column].fillna(0)
    merged = merged.sort_values(["escenario_id", "proyecto_id", "fecha"])
    correlations = []
    for (scenario, project), part in merged.groupby(["escenario_id", "proyecto_id"]):
        valid = part[["avance_observado_pct", "cantidad_consumo_proxy_periodo"]].dropna()
        corr = valid.corr().iloc[0, 1] if len(valid) >= 3 and valid.nunique().min() > 1 else np.nan
        correlations.append({"escenario": scenario, "proyecto_id": project, "n_periodos": len(valid),
                             "correlacion_pearson_descriptiva": corr,
                             "advertencia": "Asociación inducida por reglas de simulación; no es evidencia empresarial."})
    return merged, pd.DataFrame(correlations).round(4)


def figures(data, summary, relation):
    FIGURES.mkdir(parents=True, exist_ok=True)
    colors = {"favorable": "#2a9d8f", "base": "#457b9d", "adverso": "#e76f51"}
    fig, ax = plt.subplots(figsize=(8, 5))
    series = [data["recepciones"].query("escenario_id == @s")["lead_time_dias"] for s in SCENARIOS]
    ax.boxplot(series, tick_labels=SCENARIOS, showfliers=False)
    ax.set(title="Lead time simulado por escenario", ylabel="Días calendario")
    fig.tight_layout(); fig.savefig(FIGURES / "lead_time_escenarios.png", dpi=160); plt.close(fig)

    fig, ax = plt.subplots(figsize=(9, 5))
    x = np.arange(len(summary)); width = .25
    for i, column in enumerate(["cantidad_presupuestada", "cantidad_comprada", "cantidad_consumo_proxy"]):
        ax.bar(x + (i - 1) * width, summary[column], width, label=column.replace("cantidad_", ""))
    ax.set_xticks(x, summary["escenario"]); ax.set_ylabel("Cantidad agregada (unidades heterogéneas)")
    ax.set_title("Totales solo para control de reconciliación; no comparar unidades entre materiales")
    ax.legend(); fig.tight_layout(); fig.savefig(FIGURES / "cantidades_escenarios_control.png", dpi=160); plt.close(fig)

    base = relation.query("escenario_id == 'base'")
    project = base.groupby("proyecto_id")["cantidad_consumo_proxy_periodo"].sum().idxmax()
    selected = base.query("proyecto_id == @project").sort_values("fecha")
    fig, ax1 = plt.subplots(figsize=(10, 5))
    ax1.plot(selected["fecha"], selected["avance_programado_pct"], label="avance programado", color="#457b9d")
    ax1.plot(selected["fecha"], selected["avance_observado_pct"], label="avance observado", color="#e76f51")
    ax1.set_ylabel("Avance acumulado (%)"); ax1.set_xlabel("Fecha")
    ax2 = ax1.twinx(); ax2.bar(selected["fecha"], selected["cantidad_consumo_proxy_periodo"], alpha=.22, color="#2a9d8f", label="consumo proxy")
    ax2.set_ylabel("Cantidad proxy; unidades mezcladas solo para vista temporal")
    ax1.set_title(f"Avance y consumo proxy simulado — {project} — escenario base")
    ax1.legend(loc="upper left"); fig.tight_layout(); fig.savefig(FIGURES / "avance_consumo_ejemplo.png", dpi=160); plt.close(fig)


def report(manifest, tables):
    inv, duplicates, nulls, checks, dist, trace, summary, compare, relation, corr = tables
    failed = checks.query("estado != 'OK'")
    key_nulls = nulls.query("es_clave and nulos > 0")
    lines = [
        "# Diagnóstico EDA de las bases simuladas", "",
        "> Los patrones descritos pertenecen a escenarios sintéticos. No representan evidencia observada de Constructora e Inmobiliaria Independencia.", "",
        f"Ejecución: `{manifest['ejecucion_id']}`. Semilla base: `{manifest['semilla']}`.", "",
        "## Cobertura", "", inv.to_markdown(index=False), "",
        "## Controles de consistencia", "", checks.to_markdown(index=False), "",
        f"Controles que requieren revisión: **{len(failed)}**. Nulos en columnas de clave: **{len(key_nulls)}**.", "",
        "## Trazabilidad", "", trace.to_markdown(index=False), "",
        "## Resumen por escenario", "", summary.to_markdown(index=False), "",
        "## Relación avance–consumo", "",
        "Se calcula una correlación de Pearson únicamente como descripción de los datos simulados. No se interpreta como resultado inferencial ni como desempeño empresarial.", "",
        corr.to_markdown(index=False), "",
        "## Productos", "",
        "Las tablas completas están en `data/processed/eda_simulacion` y las figuras en `reports/eda_simulacion/figures`.",
        "No se ajustaron modelos estadísticos ni políticas de compra.", ""
    ]
    (REPORT / "DIAGNOSTICO_EDA_SIMULACION.md").write_text("\n".join(lines), encoding="utf-8")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True); REPORT.mkdir(parents=True, exist_ok=True)
    manifest, data = load()
    inv = inventory(data)
    duplicates, nulls, checks = quality(data)
    dist = distributions(data)
    trace = traceability(data)
    summary = scenario_summary(data)
    compare = comparisons(data)
    relation, corr = progress_consumption(data)
    outputs = {
        "inventario_bases.csv": inv, "duplicados.csv": duplicates, "nulos.csv": nulls,
        "controles_consistencia.csv": checks, "distribuciones.csv": dist,
        "trazabilidad.csv": trace, "resumen_escenarios.csv": summary,
        "comparacion_cantidades.csv": compare, "avance_consumo_periodo.csv": relation,
        "correlaciones_descriptivas.csv": corr,
    }
    for filename, table in outputs.items():
        table.to_csv(OUTPUT / filename, index=False, encoding="utf-8-sig")
    figures(data, summary, relation)
    report(manifest, (inv, duplicates, nulls, checks, dist, trace, summary, compare, relation, corr))
    review_count = len(checks.query("estado != 'OK'"))
    print(f"OK: {len(outputs)} tablas diagnósticas, 3 figuras y 1 informe; {review_count} controles por revisar.")


if __name__ == "__main__":
    main()
