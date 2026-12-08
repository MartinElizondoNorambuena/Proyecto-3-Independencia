"""Valida integridad y trazabilidad de las bases sintéticas generadas."""
import csv
import json
from collections import defaultdict
from pathlib import Path


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def validar(root):
    folder = root / "data" / "simulated"
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    budget = read_csv(folder / "maestro_presupuesto.csv")
    schedule = read_csv(folder / "programacion_obra.csv")
    errors = []
    if len(budget) != manifest["archivos_comunes"]["maestro_presupuesto.csv"]:
        errors.append("Conteo incorrecto en maestro_presupuesto")
    if len(schedule) != manifest["archivos_comunes"]["programacion_obra.csv"]:
        errors.append("Conteo incorrecto en programacion_obra")
    if any(r["origen_registro"] != "real_empresa_presto" for r in budget):
        errors.append("El presupuesto debe conservar origen real_empresa_presto")
    activity_ids = {r["actividad_id"] for r in schedule}
    budget_key = {(r["proyecto_id"], r["material_id"], r["actividad_id"], r["unidad_material"]): float(r["cantidad_referencia"]) for r in budget}
    for scenario, expected in manifest["escenarios"].items():
        current = folder / scenario
        data = {name: read_csv(current / name) for name in expected}
        for name, rows in data.items():
            if len(rows) != expected[name]:
                errors.append(f"{scenario}/{name}: conteo distinto del manifiesto")
            if any(r.get("escenario_id") != scenario or not r.get("ejecucion_id") or not r.get("semilla") for r in rows):
                errors.append(f"{scenario}/{name}: metadatos de ejecución incompletos")
        orders = data["ordenes_compra.csv"]
        receipts = data["recepciones.csv"]
        movements = data["movimientos_bodega.csv"]
        consumption = data["consumo_analitico.csv"]
        if any(r["actividad_id"] not in activity_ids for r in orders):
            errors.append(f"{scenario}: orden con actividad desconocida")
        ordered = {(r["orden_id"], r["linea_id"]): float(r["cantidad_ordenada"]) for r in orders}
        received = defaultdict(float)
        for r in receipts:
            received[(r["orden_id"], r["linea_id"])] += float(r["cantidad_recibida"])
        for key, value in ordered.items():
            if abs(value - received[key]) > max(1e-5, abs(value) * 1e-8):
                errors.append(f"{scenario}: recepción no reconcilia con orden {key}")
                break
        if any(float(r["saldo_stock"]) < -1e-6 for r in movements):
            errors.append(f"{scenario}: saldo de stock negativo")
        analytical_budget = defaultdict(float)
        analytical_purchase = defaultdict(float)
        for r in consumption:
            key = (r["proyecto_id"], r["material_id"], r["actividad_id"], r["unidad_material"])
            analytical_budget[key] += float(r["cantidad_presupuestada_periodo"])
            analytical_purchase[key] += float(r["cantidad_comprada_periodo"])
        for key, value in budget_key.items():
            if abs(value - analytical_budget[key]) > max(1e-4, abs(value) * 1e-8):
                errors.append(f"{scenario}: presupuesto periódico no reconcilia {key}")
                break
        if abs(sum(ordered.values()) - sum(analytical_purchase.values())) > 1e-3:
            errors.append(f"{scenario}: compras periódicas no reconcilian")
    if errors:
        raise ValueError("\n".join(errors))
    total = sum(manifest["archivos_comunes"].values()) + sum(sum(x.values()) for x in manifest["escenarios"].values())
    return f"OK: {len(manifest['escenarios'])} escenarios, {total} filas; órdenes, recepciones, stock y presupuesto reconciliados."


if __name__ == "__main__":
    print(validar(Path(__file__).resolve().parents[2]))
