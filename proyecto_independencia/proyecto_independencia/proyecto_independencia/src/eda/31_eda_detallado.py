"""EDA detallado por proyecto, clasificación, actividad, material y tipología.

Trabaja sobre las bases simuladas y el Maestro. Produce estadística descriptiva;
no ajusta modelos ni interpreta los escenarios como resultados empresariales.
"""
from pathlib import Path
import json

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
INPUT = ROOT / "data" / "simulated"
OUTPUT = ROOT / "data" / "processed" / "eda_detallado"
REPORT = ROOT / "reports" / "eda_detallado"
FIGURES = REPORT / "figures"
PROJECTS = ROOT / "config" / "maestro" / "proyectos.json"

SCENARIOS = ["favorable", "base", "adverso"]
CLASSIFICATIONS = ["DS19", "DS49", "DS01", "Inmobiliaria"]
BUDGET_KEY = ["proyecto_id", "actividad_id", "material_id", "unidad_material"]


def load_data():
    projects = pd.DataFrame(json.loads(PROJECTS.read_text(encoding="utf-8")))[
        ["proyecto_id", "nombre", "clasificacion_oficial", "estado_clasificacion"]
    ]
    data = {
        "presupuesto": pd.read_csv(INPUT / "maestro_presupuesto.csv"),
        "programacion": pd.read_csv(INPUT / "programacion_obra.csv"),
    }
    for name in ["avance_obra", "ordenes_compra", "recepciones", "movimientos_bodega", "consumo_analitico"]:
        data[name] = pd.concat(
            [pd.read_csv(INPUT / scenario / f"{name}.csv") for scenario in SCENARIOS],
            ignore_index=True,
        )
    return projects, data


def enrich(projects, data):
    budget = data["presupuesto"].copy()
    budget["valor_presupuesto"] = budget["cantidad_referencia"] * budget["precio_unitario_referencia"]
    project_columns = ["proyecto_id", "nombre", "clasificacion_oficial"]
    budget = budget.merge(projects[project_columns], on="proyecto_id", how="left", validate="many_to_one")

    lookup = budget[BUDGET_KEY + ["tipologia_id", "precio_unitario_referencia", "valor_presupuesto"]]
    consumption = data["consumo_analitico"].copy()
    consumption = consumption.rename(columns={"tipologia_id": "tipologia_id_origen"})
    consumption = consumption.merge(lookup, on=BUDGET_KEY, how="left", validate="many_to_one")
    consumption["tipologia_id"] = consumption["tipologia_id_origen"].fillna(consumption["tipologia_id"])
    consumption["valor_presupuesto_periodo"] = (
        consumption["cantidad_presupuestada_periodo"] * consumption["precio_unitario_referencia"]
    )
    consumption["valor_compra_referencia_periodo"] = (
        consumption["cantidad_comprada_periodo"] * consumption["precio_unitario_referencia"]
    )
    consumption["valor_consumo_proxy_referencia_periodo"] = (
        consumption["cantidad_observada_proxy_periodo"] * consumption["precio_unitario_referencia"]
    )
    consumption = consumption.merge(projects[project_columns], on="proyecto_id", how="left", validate="many_to_one")
    return budget, consumption


def project_summary(projects, data, budget, consumption):
    budget_project = budget.groupby("proyecto_id", as_index=False).agg(
        actividades_presupuestadas=("actividad_id", "nunique"),
        materiales=("material_id", "nunique"),
        tipologias_presupuesto=("tipologia_id", lambda x: x.dropna().nunique()),
        valor_presupuesto_referencia=("valor_presupuesto", "sum"),
    )
    orders = data["ordenes_compra"].groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        ordenes=("orden_id", "nunique"),
        proveedores=("proveedor_id", "nunique"),
        valor_compras=("valor_orden", "sum"),
    )
    receipts = data["recepciones"].copy()
    receipts["entrega_parcial_bool"] = receipts["entrega_parcial"].astype(str).str.lower().eq("true")
    receipts = receipts.groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        recepciones=("recepcion_id", "nunique"),
        lead_time_medio_dias=("lead_time_dias", "mean"),
        lead_time_p90_dias=("lead_time_dias", lambda x: x.quantile(.9)),
        entregas_parciales_pct=("entrega_parcial_bool", lambda x: 100 * x.mean()),
    )
    exits = data["movimientos_bodega"].query("tipo_movimiento == 'salida'").copy()
    exits["vinculada_actividad"] = exits["actividad_id"].notna()
    exits = exits.groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        salidas_bodega=("movimiento_id", "count"),
        salidas_vinculadas_actividad_pct=("vinculada_actividad", lambda x: 100 * x.mean()),
    )
    stock = data["movimientos_bodega"].groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        stock_minimo=("saldo_stock", "min")
    )
    progress = data["avance_obra"].sort_values("fecha_corte").groupby(
        ["escenario_id", "proyecto_id", "actividad_id"], as_index=False
    ).tail(1)
    progress = progress.merge(
        data["programacion"][["actividad_id", "peso_actividad"]], on="actividad_id", how="left", validate="many_to_one"
    )
    progress["avance_final_ponderado"] = progress["avance_observado_pct"] * progress["peso_actividad"]
    progress = progress.groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        avance_observado_ultimo_pct=("avance_final_ponderado", "sum"),
        retraso_medio_actividad_dias=("retraso_simulado_dias", "mean"),
        retraso_maximo_actividad_dias=("retraso_simulado_dias", "max"),
    )
    analytical = consumption.groupby(["escenario_id", "proyecto_id"], as_index=False).agg(
        valor_presupuesto_periodico=("valor_presupuesto_periodo", "sum"),
        valor_compra_referencia=("valor_compra_referencia_periodo", "sum"),
        valor_consumo_proxy_referencia=("valor_consumo_proxy_referencia_periodo", "sum"),
    )
    scenarios = pd.MultiIndex.from_product(
        [SCENARIOS, projects["proyecto_id"]], names=["escenario_id", "proyecto_id"]
    ).to_frame(index=False)
    result = scenarios.merge(projects, on="proyecto_id", how="left")
    for frame, keys in [
        (budget_project, ["proyecto_id"]), (orders, ["escenario_id", "proyecto_id"]),
        (receipts, ["escenario_id", "proyecto_id"]), (exits, ["escenario_id", "proyecto_id"]),
        (stock, ["escenario_id", "proyecto_id"]), (progress, ["escenario_id", "proyecto_id"]),
        (analytical, ["escenario_id", "proyecto_id"]),
    ]:
        result = result.merge(frame, on=keys, how="left", validate="many_to_one")
    result["ratio_valor_compra_presupuesto"] = result["valor_compras"] / result["valor_presupuesto_referencia"]
    result["ratio_valor_proxy_presupuesto"] = (
        result["valor_consumo_proxy_referencia"] / result["valor_presupuesto_referencia"]
    )
    return result.round(4)


def classification_summary(project_summary):
    rows = []
    for scenario in SCENARIOS:
        for classification in CLASSIFICATIONS:
            part = project_summary.query(
                "escenario_id == @scenario and clasificacion_oficial == @classification"
            )
            rows.append({
                "escenario_id": scenario,
                "clasificacion_oficial": classification,
                "proyectos": part["proyecto_id"].nunique(),
                "valor_presupuesto_referencia": part["valor_presupuesto_referencia"].sum(min_count=1),
                "valor_compras": part["valor_compras"].sum(min_count=1),
                "valor_consumo_proxy_referencia": part["valor_consumo_proxy_referencia"].sum(min_count=1),
                "lead_time_medio_dias": part["lead_time_medio_dias"].mean(),
                "entregas_parciales_pct": part["entregas_parciales_pct"].mean(),
                "salidas_vinculadas_actividad_pct": part["salidas_vinculadas_actividad_pct"].mean(),
                "retraso_medio_actividad_dias": part["retraso_medio_actividad_dias"].mean(),
                "avance_observado_ultimo_pct": part["avance_observado_ultimo_pct"].mean(),
            })
    result = pd.DataFrame(rows)
    result["ratio_valor_compra_presupuesto"] = result["valor_compras"] / result["valor_presupuesto_referencia"]
    result["ratio_valor_proxy_presupuesto"] = (
        result["valor_consumo_proxy_referencia"] / result["valor_presupuesto_referencia"]
    )
    return result.round(4)


def activity_summary(data, budget, consumption, projects):
    budget_activity = budget.groupby(["proyecto_id", "actividad_id"], as_index=False).agg(
        actividad_nombre_presupuesto=("material_descripcion", "count"),
        materiales=("material_id", "nunique"),
        valor_presupuesto_referencia=("valor_presupuesto", "sum"),
    ).drop(columns="actividad_nombre_presupuesto")
    analytical = consumption.groupby(["escenario_id", "proyecto_id", "actividad_id"], as_index=False).agg(
        valor_compra_referencia=("valor_compra_referencia_periodo", "sum"),
        valor_consumo_proxy_referencia=("valor_consumo_proxy_referencia_periodo", "sum"),
    )
    final = data["avance_obra"].sort_values("fecha_corte").groupby(
        ["escenario_id", "proyecto_id", "actividad_id"], as_index=False
    ).tail(1)[["escenario_id", "proyecto_id", "actividad_id", "avance_programado_pct", "avance_observado_pct", "retraso_simulado_dias"]]
    result = pd.concat(
        [data["programacion"].assign(escenario_id=scenario) for scenario in SCENARIOS],
        ignore_index=True,
    )[["escenario_id", "proyecto_id", "actividad_id", "actividad_nombre", "duracion_plan_dias"]]
    result = result.merge(analytical, on=["escenario_id", "proyecto_id", "actividad_id"], how="left", validate="one_to_one")
    result = result.merge(budget_activity, on=["proyecto_id", "actividad_id"], how="left", validate="many_to_one")
    result = result.merge(final, on=["escenario_id", "proyecto_id", "actividad_id"], how="left", validate="one_to_one")
    result = result.merge(projects[["proyecto_id", "nombre", "clasificacion_oficial"]], on="proyecto_id", how="left")
    for column in ["materiales", "valor_presupuesto_referencia", "valor_compra_referencia", "valor_consumo_proxy_referencia"]:
        result[column] = result[column].fillna(0)
    result["ratio_valor_proxy_presupuesto"] = result["valor_consumo_proxy_referencia"] / result["valor_presupuesto_referencia"]
    return result.round(4)


def material_summary(consumption):
    keys = ["escenario_id", "proyecto_id", "nombre", "clasificacion_oficial", "material_id", "unidad_material"]
    result = consumption.groupby(keys, as_index=False).agg(
        tipologias=("tipologia_id", lambda x: x.dropna().nunique()),
        valor_presupuesto_referencia=("valor_presupuesto_periodo", "sum"),
        valor_compra_referencia=("valor_compra_referencia_periodo", "sum"),
        valor_consumo_proxy_referencia=("valor_consumo_proxy_referencia_periodo", "sum"),
    )
    result["ratio_valor_compra_presupuesto"] = result["valor_compra_referencia"] / result["valor_presupuesto_referencia"]
    result["ratio_valor_proxy_presupuesto"] = result["valor_consumo_proxy_referencia"] / result["valor_presupuesto_referencia"]
    result["ranking_valor_en_proyecto"] = result.groupby(["escenario_id", "proyecto_id"])[
        "valor_presupuesto_referencia"
    ].rank(method="dense", ascending=False).astype(int)
    return result.round(4)


def typology_summary(consumption):
    part = consumption.loc[consumption["tipologia_id"].notna()].copy()
    keys = ["escenario_id", "proyecto_id", "nombre", "clasificacion_oficial", "tipologia_id"]
    result = part.groupby(keys, as_index=False).agg(
        actividades=("actividad_id", "nunique"),
        materiales=("material_id", "nunique"),
        valor_presupuesto_referencia=("valor_presupuesto_periodo", "sum"),
        valor_compra_referencia=("valor_compra_referencia_periodo", "sum"),
        valor_consumo_proxy_referencia=("valor_consumo_proxy_referencia_periodo", "sum"),
    )
    result["ratio_valor_proxy_presupuesto"] = result["valor_consumo_proxy_referencia"] / result["valor_presupuesto_referencia"]
    result["metodo_recuperacion_tipologia"] = "cruce exacto con maestro_presupuesto"
    return result.round(4)


def coverage(projects, data, budget, consumption):
    original = data["consumo_analitico"]
    movements = data["movimientos_bodega"].query("tipo_movimiento == 'salida'")
    rows = [
        ("clasificacion_proyecto", 100 * projects["clasificacion_oficial"].notna().mean(), "Maestro", "Clasificación oficial presente."),
        ("representacion_DS01", 100 * projects["clasificacion_oficial"].eq("DS01").mean(), "Maestro", "No se inventan proyectos para completar el dominio."),
        ("tipologia_presupuesto", 100 * budget["tipologia_id"].notna().mean(), "Presupuesto", "Disponibilidad original."),
        ("tipologia_consumo_origen", 100 * original["tipologia_id"].notna().mean(), "Consumo simulado", "Disponibilidad original."),
        ("tipologia_consumo_recuperada", 100 * consumption["tipologia_id"].notna().mean(), "Cruce presupuesto", "Recuperación por llave exacta."),
        ("actividad_salida_bodega", 100 * movements["actividad_id"].notna().mean(), "Bodega", "Cobertura global de salidas."),
    ]
    return pd.DataFrame(rows, columns=["dimension", "cobertura_pct", "fuente", "interpretacion"]).round(3)


def create_figures(projects, project, classification, material):
    FIGURES.mkdir(parents=True, exist_ok=True)
    base = project.query("escenario_id == 'base'").sort_values("valor_presupuesto_referencia")
    fig, ax = plt.subplots(figsize=(11, 6))
    colors = base["clasificacion_oficial"].map({"DS19": "#457b9d", "DS49": "#2a9d8f", "DS01": "#e9c46a", "Inmobiliaria": "#e76f51"})
    ax.barh(base["nombre"], base["valor_presupuesto_referencia"] / 1e9, color=colors)
    ax.set(title="Valor presupuestado de referencia por proyecto — escenario base", xlabel="Miles de millones de CLP")
    fig.tight_layout(); fig.savefig(FIGURES / "presupuesto_por_proyecto.png", dpi=160); plt.close(fig)

    represented = classification.query("proyectos > 0").copy()
    fig, axes = plt.subplots(1, 2, figsize=(12, 5), sharex=True)
    for scenario, marker in zip(SCENARIOS, ["o", "s", "^"]):
        part = represented.query("escenario_id == @scenario")
        axes[0].plot(part["clasificacion_oficial"], part["ratio_valor_compra_presupuesto"], marker=marker, label=scenario)
        axes[1].plot(part["clasificacion_oficial"], part["ratio_valor_proxy_presupuesto"], marker=marker, label=scenario)
    axes[0].set_title("Compra / presupuesto"); axes[1].set_title("Consumo proxy / presupuesto")
    for ax in axes: ax.axhline(1, color="gray", linestyle="--", linewidth=1); ax.tick_params(axis="x", rotation=20)
    axes[0].set_ylabel("Razón de valor"); axes[1].legend()
    fig.suptitle("Comparaciones monetarias descriptivas por clasificación")
    fig.tight_layout(); fig.savefig(FIGURES / "ratios_por_clasificacion.png", dpi=160); plt.close(fig)

    lead = project.pivot(index="nombre", columns="escenario_id", values="lead_time_medio_dias").reindex(columns=SCENARIOS)
    fig, ax = plt.subplots(figsize=(8, 6))
    image = ax.imshow(lead.values, aspect="auto", cmap="YlOrRd")
    ax.set_xticks(range(len(lead.columns)), lead.columns); ax.set_yticks(range(len(lead.index)), lead.index)
    for i in range(len(lead.index)):
        for j in range(len(lead.columns)): ax.text(j, i, f"{lead.iloc[i, j]:.1f}", ha="center", va="center", fontsize=8)
    ax.set_title("Lead time medio simulado por proyecto (días)"); fig.colorbar(image, ax=ax, shrink=.8)
    fig.tight_layout(); fig.savefig(FIGURES / "lead_time_por_proyecto.png", dpi=160); plt.close(fig)

    top = material.query("escenario_id == 'base'").groupby("material_id", as_index=False)["valor_presupuesto_referencia"].sum().nlargest(15, "valor_presupuesto_referencia").sort_values("valor_presupuesto_referencia")
    fig, ax = plt.subplots(figsize=(9, 6))
    ax.barh(top["material_id"], top["valor_presupuesto_referencia"] / 1e9, color="#457b9d")
    ax.set(title="15 materiales de mayor valor presupuestado — escenario base", xlabel="Miles de millones de CLP")
    fig.tight_layout(); fig.savefig(FIGURES / "materiales_mayor_valor.png", dpi=160); plt.close(fig)


def write_report(tables):
    project, classification, activity, material, typology, coverage = tables
    base = project.query("escenario_id == 'base'")
    class_base = classification.query("escenario_id == 'base'")
    lines = [
        "# EDA detallado de las bases simuladas", "",
        "> Todos los resultados operacionales son sintéticos. Los nombres, clasificaciones y anclas presupuestarias provienen del Maestro; no representan desempeño observado de la empresa.", "",
        "## Cobertura de dimensiones", "", coverage.to_markdown(index=False), "",
        "La clasificación DS01 forma parte del dominio oficial, pero no hay proyectos DS01 en los nueve archivos actuales. Se conserva con cero proyectos en las tablas de cobertura.", "",
        "`tipologia_id` está vacía en la salida original de consumo simulado. El EDA la recupera únicamente cuando existe una coincidencia exacta con el presupuesto por proyecto, actividad, material y unidad.", "",
        "## Escenario base por proyecto", "",
        base[["proyecto_id", "nombre", "clasificacion_oficial", "valor_presupuesto_referencia", "ratio_valor_compra_presupuesto", "ratio_valor_proxy_presupuesto", "lead_time_medio_dias", "salidas_vinculadas_actividad_pct"]].to_markdown(index=False), "",
        "## Escenario base por clasificación", "",
        class_base.to_markdown(index=False), "",
        "## Alcance", "",
        f"Se generaron {len(project)} filas proyecto-escenario, {len(classification)} filas clasificación-escenario, {len(activity)} filas actividad-escenario, {len(material)} filas material-escenario y {len(typology)} filas tipología-escenario.", "",
        "Las razones agregadas utilizan valores monetarios de referencia para evitar sumar cantidades con unidades incompatibles. El valor del consumo proxy usa el precio unitario de referencia y no equivale a un costo contable observado.", "",
        "No se ajustaron modelos estadísticos, predictivos ni políticas de compra.", "",
    ]
    REPORT.mkdir(parents=True, exist_ok=True)
    (REPORT / "DIAGNOSTICO_EDA_DETALLADO.md").write_text("\n".join(lines), encoding="utf-8")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    projects, data = load_data()
    budget, consumption = enrich(projects, data)
    project = project_summary(projects, data, budget, consumption)
    classification = classification_summary(project)
    activity = activity_summary(data, budget, consumption, projects)
    material = material_summary(consumption)
    typology = typology_summary(consumption)
    dimension_coverage = coverage(projects, data, budget, consumption)
    outputs = {
        "resumen_proyecto_escenario.csv": project,
        "resumen_clasificacion_escenario.csv": classification,
        "resumen_actividad_escenario.csv": activity,
        "resumen_material_escenario.csv": material,
        "resumen_tipologia_escenario.csv": typology,
        "cobertura_dimensiones.csv": dimension_coverage,
    }
    for filename, frame in outputs.items():
        frame.to_csv(OUTPUT / filename, index=False, encoding="utf-8-sig")
    create_figures(projects, project, classification, material)
    write_report((project, classification, activity, material, typology, dimension_coverage))
    print(f"OK: {len(outputs)} tablas detalladas, 4 figuras y 1 informe; sin ajuste de modelos.")


if __name__ == "__main__":
    main()
