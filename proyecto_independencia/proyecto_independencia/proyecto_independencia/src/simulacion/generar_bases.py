"""Genera bases sintéticas reemplazables usando Presto como ancla real.

No modifica data/raw, no ajusta modelos y etiqueta el origen de cada registro.
"""
from __future__ import annotations

import csv
import hashlib
import json
import math
import random
from collections import defaultdict
from datetime import date, datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "config" / "simulacion" / "escenarios.json"
PROJECTS = ROOT / "config" / "maestro" / "proyectos.json"
PRESTO = ROOT / "data" / "interim" / "eda" / "presto_consolidado.csv"
OUT = ROOT / "data" / "simulated"


def numero(value, default=0.0):
    try:
        text = str(value).strip().replace(" ", "").replace(",", ".")
        return float(text) if text else default
    except (TypeError, ValueError):
        return default


def stable(prefix, *parts):
    digest = hashlib.sha1("|".join(map(str, parts)).encode("utf-8")).hexdigest()[:12]
    return f"{prefix}-{digest}"


def add_business_days(day, amount):
    step = 1 if amount >= 0 else -1
    remaining = abs(int(amount))
    current = day
    while remaining:
        current += timedelta(days=step)
        if current.weekday() < 5:
            remaining -= 1
    return current


def business_days(start, end):
    current, count = start, 0
    while current <= end:
        if current.weekday() < 5:
            count += 1
        current += timedelta(days=1)
    return count


def monday(day):
    return day - timedelta(days=day.weekday())


def dates_weekly(start, end):
    current = monday(start)
    while current <= end:
        yield current
        current += timedelta(days=7)


def write_csv(path, rows, fields):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def load_anchors(config):
    projects = json.loads(PROJECTS.read_text(encoding="utf-8"))
    by_file = {Path(p["archivo_presto"]).name: p for p in projects}
    groups = {}
    materials = defaultdict(lambda: defaultdict(lambda: {"cantidad": 0.0, "importe": 0.0, "precio_num": 0.0,
                                                        "precio_den": 0.0, "descripcion": "", "tipologia": ""}))
    first_order = {}
    with PRESTO.open(encoding="utf-8-sig", newline="") as handle:
        for ix, row in enumerate(csv.DictReader(handle)):
            project = by_file.get(row["archivo_origen"])
            if not project or row["Tipo"].strip().casefold() != "material":
                continue
            group_key = (project["proyecto_id"], row["Capitulo"].strip(), row["Capitulos"].strip())
            if group_key not in groups:
                first_order[group_key] = ix
                groups[group_key] = {"proyecto_id": project["proyecto_id"], "proyecto_nombre": project["nombre"],
                                     "clasificacion": project["clasificacion_oficial"], "capitulo": group_key[1],
                                     "subcapitulo": group_key[2], "importe": 0.0}
            amount = max(0.0, numero(row["Cantidad Total"], numero(row["Cantidad"])))
            price = max(0.0, numero(row["Precio Unit. ($)"]))
            value = max(0.0, numero(row["Importe Total ($)"], amount * price))
            groups[group_key]["importe"] += value
            material_key = (row["Codigo"].strip(), row["Unidad"].strip())
            item = materials[group_key][material_key]
            item["cantidad"] += amount
            item["importe"] += value
            item["precio_num"] += price * amount
            item["precio_den"] += amount
            item["descripcion"] = row["Descripcion"].strip()
            item["tipologia"] = row["Agrupacion"].strip()
    selected = {}
    for key, items in materials.items():
        valid = [(mk, value) for mk, value in items.items()
                 if mk[0] and mk[1] and value["cantidad"] > 0]
        # Se conservan todos los materiales válidos. El orden por importe solo
        # facilita la lectura y no excluye registros ni reduce la cobertura.
        selected[key] = sorted(valid, key=lambda x: (-x[1]["importe"], x[0]))
    ordered_groups = sorted(groups, key=lambda k: (groups[k]["proyecto_id"], first_order[k], k))
    return projects, groups, selected, ordered_groups


def build_schedule(config, groups, ordered_groups):
    # Esta es una mecánica sintética de demostración. La secuencia, la duración
    # basada en importe y el desfase entre proyectos no están calibrados con una
    # Carta Gantt de Independencia; deberán sustituirse por dicha fuente.
    start_portfolio = date.fromisoformat(config["inicio_portafolio"])
    by_project = defaultdict(list)
    for key in ordered_groups:
        by_project[key[0]].append(key)
    rows, lookup = [], {}
    for project_ix, project_id in enumerate(sorted(by_project)):
        keys = by_project[project_id]
        max_value = max([groups[k]["importe"] for k in keys] + [1.0])
        cursor = start_portfolio + timedelta(days=14 * project_ix)
        total_value = sum(max(0.0, groups[k]["importe"]) for k in keys) or len(keys)
        previous = None
        for seq, key in enumerate(keys, 1):
            group = groups[key]
            ratio = math.sqrt(max(0.0, group["importe"]) / max_value)
            duration = 10 + round(30 * ratio)
            start = cursor
            finish = add_business_days(start, duration - 1)
            activity_id = stable("ACT", project_id, group["capitulo"], group["subcapitulo"])
            weight = (max(0.0, group["importe"]) / total_value) if total_value else 1 / len(keys)
            row = {
                "actividad_id": activity_id, "proyecto_id": project_id, "partida_id": "",
                "tipologia_id": "", "actividad_nombre": f"{group['capitulo']} | {group['subcapitulo']}",
                "fecha_inicio_plan": start.isoformat(), "fecha_fin_plan": finish.isoformat(),
                "duracion_plan_dias": business_days(start, finish), "predecesoras": previous or "",
                "peso_actividad": round(weight, 8), "origen_registro": "simulado_desde_presto",
                "regla_origen": "actividad desde Capitulo/Capitulos; fechas sintéticas; peso por Importe Total real"
            }
            rows.append(row)
            lookup[key] = row
            previous = activity_id
            cursor = add_business_days(finish, 1)
    return rows, lookup


def build_budget(groups, selected, schedule_lookup):
    rows = []
    for key, items in selected.items():
        activity = schedule_lookup[key]
        for (code, unit), item in items:
            price = item["precio_num"] / item["precio_den"] if item["precio_den"] else 0.0
            rows.append({
                "proyecto_id": key[0], "actividad_id": activity["actividad_id"], "partida_id": "",
                "tipologia_id": item["tipologia"], "material_id": code, "material_descripcion": item["descripcion"],
                "unidad_material": unit, "cantidad_referencia": round(item["cantidad"], 6),
                "precio_unitario_referencia": round(price, 4), "importe_referencia": round(item["importe"], 2),
                "origen_registro": "real_empresa_presto", "regla_origen": "agregación de filas Material por proyecto, actividad, código y unidad"
            })
    return rows


def progress_rows(schedule, scenario, metadata, rng):
    # Curvas lineales y retraso normal truncado: mecanismo hipotético para
    # sensibilidad, no estimación empírica del avance de la empresa.
    rows = []
    for activity in schedule:
        start = date.fromisoformat(activity["fecha_inicio_plan"])
        finish = date.fromisoformat(activity["fecha_fin_plan"])
        delay_weeks = max(0.0, rng.gauss(scenario["retraso_avance_medio_semanas"], scenario["retraso_avance_sd_semanas"]))
        delay_days = round(delay_weeks * 7)
        observed_finish = finish + timedelta(days=delay_days)
        total_plan = max(1, (finish - start).days)
        total_obs = max(1, (observed_finish - start).days)
        for cut in dates_weekly(start, observed_finish):
            planned = min(100.0, max(0.0, 100 * (cut - start).days / total_plan))
            observed = min(100.0, max(0.0, 100 * (cut - start).days / total_obs))
            rows.append({
                "actividad_id": activity["actividad_id"], "proyecto_id": activity["proyecto_id"],
                "fecha_corte": cut.isoformat(), "avance_programado_pct": round(planned, 3),
                "avance_observado_pct": round(observed, 3), "retraso_simulado_dias": delay_days,
                "origen_registro": "simulado", **metadata
            })
    return rows


def operational_rows(budget, schedule_by_id, scenario, metadata, rng, provider_count):
    # Órdenes, recepciones y movimientos se generan con anclas del presupuesto.
    # Parámetros y distribuciones son exploratorios hasta contar con registros
    # locales o elicitación experta documentada.
    orders, receipts, movement_events, need_events = [], [], [], []
    totals_pm = defaultdict(float)
    for b in budget:
        totals_pm[(b["proyecto_id"], b["material_id"], b["unidad_material"])] += b["cantidad_referencia"]
    portfolio_start = min(date.fromisoformat(x["fecha_inicio_plan"]) for x in schedule_by_id.values())
    for (project_id, material_id, unit), total in totals_pm.items():
        qty = total * scenario["stock_inicial_proporcion"]
        if qty > 0:
            movement_events.append({"project": project_id, "material": material_id, "unit": unit,
                                    "date": portfolio_start - timedelta(days=1), "type": "entrada_saldo_inicial",
                                    "qty": qty, "activity": "", "receipt": "", "proxy": False})
    for ix, b in enumerate(budget, 1):
        activity = schedule_by_id[b["actividad_id"]]
        start = date.fromisoformat(activity["fecha_inicio_plan"])
        finish = date.fromisoformat(activity["fecha_fin_plan"])
        lead = rng.randint(scenario["lead_time_min_dias"], scenario["lead_time_max_dias"])
        # Anticipar la orden por el peor retraso del escenario para mantener
        # inventario no negativo sin ocultar faltantes mediante truncamiento.
        order_date = start - timedelta(days=lead + scenario["retraso_recepcion_max_dias"] + 3)
        committed = order_date + timedelta(days=lead)
        actual = max(order_date, committed + timedelta(days=rng.randint(scenario["retraso_recepcion_min_dias"], scenario["retraso_recepcion_max_dias"])))
        quantity = b["cantidad_referencia"] * scenario["factor_cantidad_compra"]
        # El precio unitario simulado conserva la referencia de Presto.
        # No se agrega variación aleatoria sin una fecha base comparable.
        # Se conserva un sorteo normal sin usarlo para mantener estables los
        # sorteos posteriores de la versión anterior con la misma semilla.
        rng.gauss(1.0, 1.0)
        price = b["precio_unitario_referencia"]
        order_id = stable("OC", metadata["escenario_id"], b["proyecto_id"], b["actividad_id"], b["material_id"], b["unidad_material"])
        provider = f"PROV-{1 + int(hashlib.sha1(b['material_id'].encode('utf-8')).hexdigest()[:6], 16) % provider_count:03d}"
        orders.append({
            "orden_id": order_id, "linea_id": 1, "proyecto_id": b["proyecto_id"], "material_id": b["material_id"],
            "unidad_material": b["unidad_material"], "proveedor_id": provider, "fecha_orden": order_date.isoformat(),
            "cantidad_ordenada": round(quantity, 6), "precio_unitario_compra": round(price, 4),
            "valor_orden": round(quantity * price, 2), "fecha_comprometida": committed.isoformat(),
            "actividad_id": b["actividad_id"], "origen_registro": "simulado_con_ancla_presto", **metadata
        })
        fractions = [0.6, 0.4] if rng.random() < scenario["probabilidad_entrega_parcial"] else [1.0]
        for part, fraction in enumerate(fractions, 1):
            receipt_date = actual + timedelta(days=part - 1)
            receipt_id = stable("REC", order_id, part)
            received = quantity * fraction
            receipts.append({
                "recepcion_id": receipt_id, "orden_id": order_id, "linea_id": 1, "proyecto_id": b["proyecto_id"],
                "material_id": b["material_id"], "unidad_material": b["unidad_material"],
                "fecha_recepcion": receipt_date.isoformat(), "cantidad_recibida": round(received, 6),
                "lead_time_dias": (receipt_date - order_date).days, "entrega_parcial": len(fractions) > 1,
                "origen_registro": "simulado", **metadata
            })
            movement_events.append({"project": b["proyecto_id"], "material": b["material_id"], "unit": b["unidad_material"],
                                    "date": receipt_date, "type": "entrada_compra", "qty": received,
                                    "activity": "", "receipt": receipt_id, "proxy": False})
        total_need = b["cantidad_referencia"]
        total_exit = total_need * scenario["factor_consumo_total"]
        periods = list(dates_weekly(start, finish)) or [start]
        weights = [math.sin(math.pi * (i + 0.5) / len(periods)) for i in range(len(periods))]
        norm = sum(weights) or 1.0
        for period, weight in zip(periods, weights):
            budget_period = total_need * weight / norm
            exit_qty = total_exit * weight / norm
            linked = rng.random() < scenario["cobertura_consumo_proxy"]
            movement_events.append({"project": b["proyecto_id"], "material": b["material_id"], "unit": b["unidad_material"],
                                    "date": period + timedelta(days=4), "type": "salida", "qty": exit_qty,
                                    "activity": b["actividad_id"] if linked else "", "receipt": "", "proxy": linked})
            need_events.append({"project": b["proyecto_id"], "material": b["material_id"], "unit": b["unidad_material"],
                                "activity": b["actividad_id"], "period": period, "budget": budget_period,
                                "proxy": exit_qty if linked else 0.0, "eligible": exit_qty if linked else 0.0,
                                "total_exit": exit_qty})
    movements = []
    balances = defaultdict(float)
    movement_events.sort(key=lambda x: (x["project"], x["material"], x["unit"], x["date"], 0 if x["type"].startswith("entrada") else 1))
    for ix, event in enumerate(movement_events, 1):
        key = (event["project"], event["material"], event["unit"])
        sign = 1 if event["type"].startswith("entrada") else -1
        balances[key] += sign * event["qty"]
        movements.append({
            "movimiento_id": f"MOV-{metadata['escenario_id']}-{ix:07d}", "proyecto_id": event["project"],
            "material_id": event["material"], "unidad_material": event["unit"], "bodega_id": f"BOD-{event['project']}",
            "actividad_id": event["activity"], "recepcion_id": event["receipt"],
            "fecha_movimiento": datetime.combine(event["date"], datetime.min.time()).replace(hour=12).isoformat(),
            "tipo_movimiento": event["type"], "cantidad_movimiento": round(event["qty"], 6),
            "saldo_stock": round(balances[key], 6), "es_consumo_proxy": event["proxy"],
            "origen_registro": "simulado", **metadata
        })
    analytical = defaultdict(lambda: {"budget": 0.0, "purchased": 0.0, "proxy": 0.0,
                                      "eligible": 0.0, "total_exit": 0.0, "unit": ""})
    for event in need_events:
        key = (event["project"], event["material"], event["activity"], event["period"])
        analytical[key]["budget"] += event["budget"]
        analytical[key]["proxy"] += event["proxy"]
        analytical[key]["eligible"] += event["eligible"]
        analytical[key]["total_exit"] += event["total_exit"]
        analytical[key]["unit"] = event["unit"]
    for order in orders:
        key = (order["proyecto_id"], order["material_id"], order["actividad_id"], monday(date.fromisoformat(order["fecha_orden"])))
        analytical[key]["purchased"] += order["cantidad_ordenada"]
        analytical[key]["unit"] = order["unidad_material"]
    consumption = []
    for key in sorted(analytical):
        project, material, activity, period = key
        event = analytical[key]
        coverage = 100 * event["eligible"] / event["total_exit"] if event["total_exit"] else 0.0
        consumption.append({
            "proyecto_id": project, "material_id": material, "partida_id": "", "tipologia_id": "",
            "actividad_id": activity, "unidad_material": event["unit"], "periodo": period.isoformat(),
            "cantidad_presupuestada_periodo": round(event["budget"], 6),
            "cantidad_comprada_periodo": round(event["purchased"], 6),
            "cantidad_observada_proxy_periodo": round(event["proxy"], 6), "cobertura_consumo_pct": round(coverage, 2),
            "origen_registro": "derivado_de_simulados_y_presto", **metadata
        })
    return orders, receipts, movements, consumption


def generate():
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    _, groups, selected, ordered_groups = load_anchors(config)
    schedule, schedule_lookup = build_schedule(config, groups, ordered_groups)
    budget = build_budget(groups, selected, schedule_lookup)
    OUT.mkdir(parents=True, exist_ok=True)
    write_csv(OUT / "maestro_presupuesto.csv", budget, list(budget[0]))
    write_csv(OUT / "programacion_obra.csv", schedule, list(schedule[0]))
    schedule_by_id = {x["actividad_id"]: x for x in schedule}
    version = int(config.get("version", 1))
    manifest = {"version": version, "ejecucion_id": f"SIM-{config['semilla']}-v{version}", "semilla": config["semilla"],
                "advertencia": config["advertencia"], "nota_parametrizacion": config.get("nota_parametrizacion", {}),
                "fuentes": {"real": "Presto consolidado", "simulada": "escenarios.json"},
                "archivos_comunes": {}, "escenarios": {}}
    manifest["archivos_comunes"] = {"maestro_presupuesto.csv": len(budget), "programacion_obra.csv": len(schedule)}
    for scenario_ix, scenario in enumerate(config["escenarios"]):
        rng = random.Random(config["semilla"] + scenario_ix * 1000)
        metadata = {"escenario_id": scenario["escenario_id"], "ejecucion_id": manifest["ejecucion_id"], "semilla": config["semilla"] + scenario_ix * 1000}
        progress = progress_rows(schedule, scenario, metadata, rng)
        orders, receipts, movements, consumption = operational_rows(
            budget, schedule_by_id, scenario, metadata, rng, int(config["proveedores_anonimos"]))
        folder = OUT / scenario["escenario_id"]
        datasets = {
            "avance_obra.csv": progress, "ordenes_compra.csv": orders, "recepciones.csv": receipts,
            "movimientos_bodega.csv": movements, "consumo_analitico.csv": consumption
        }
        manifest["escenarios"][scenario["escenario_id"]] = {}
        for filename, rows in datasets.items():
            if not rows:
                raise ValueError(f"Sin filas para {filename} en {scenario['escenario_id']}")
            write_csv(folder / filename, rows, list(rows[0]))
            manifest["escenarios"][scenario["escenario_id"]][filename] = len(rows)
    (OUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    return manifest


if __name__ == "__main__":
    result = generate()
    print(json.dumps(result, ensure_ascii=False, indent=2))
