"""Valida la estructura y las advertencias del EDA detallado simulado."""
import csv
from pathlib import Path


TABLES = {
    "resumen_proyecto_escenario.csv",
    "resumen_clasificacion_escenario.csv",
    "resumen_actividad_escenario.csv",
    "resumen_material_escenario.csv",
    "resumen_tipologia_escenario.csv",
    "cobertura_dimensiones.csv",
}
FIGURES = {
    "presupuesto_por_proyecto.png",
    "ratios_por_clasificacion.png",
    "lead_time_por_proyecto.png",
    "materiales_mayor_valor.png",
}
SCENARIOS = {"favorable", "base", "adverso"}
CLASSIFICATIONS = {"DS19", "DS49", "DS01", "Inmobiliaria"}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def validar(root):
    output = root / "data" / "processed" / "eda_detallado"
    report_folder = root / "reports" / "eda_detallado"
    errors = []
    missing_tables = TABLES - {p.name for p in output.glob("*.csv")}
    missing_figures = FIGURES - {p.name for p in (report_folder / "figures").glob("*.png")}
    if missing_tables:
        errors.append(f"Faltan tablas: {sorted(missing_tables)}")
    if missing_figures:
        errors.append(f"Faltan figuras: {sorted(missing_figures)}")
    report = report_folder / "DIAGNOSTICO_EDA_DETALLADO.md"
    if not report.exists():
        errors.append("Falta el informe detallado")
    if errors:
        raise ValueError("\n".join(errors))

    projects = read_csv(output / "resumen_proyecto_escenario.csv")
    classes = read_csv(output / "resumen_clasificacion_escenario.csv")
    activities = read_csv(output / "resumen_actividad_escenario.csv")
    materials = read_csv(output / "resumen_material_escenario.csv")
    typologies = read_csv(output / "resumen_tipologia_escenario.csv")
    coverage = {row["dimension"]: float(row["cobertura_pct"]) for row in read_csv(output / "cobertura_dimensiones.csv")}

    if len(projects) != 27 or {row["escenario_id"] for row in projects} != SCENARIOS:
        errors.append("El resumen debe contener 9 proyectos x 3 escenarios")
    if any(not row["nombre"] or row["clasificacion_oficial"] not in CLASSIFICATIONS - {"DS01"} for row in projects):
        errors.append("Hay proyectos sin nombre/clasificación o se inventó un proyecto DS01")
    expected_class_keys = {(s, c) for s in SCENARIOS for c in CLASSIFICATIONS}
    if len(classes) != 12 or {(r["escenario_id"], r["clasificacion_oficial"]) for r in classes} != expected_class_keys:
        errors.append("El resumen no conserva el dominio completo de clasificaciones")
    if any(int(float(row["proyectos"])) != 0 for row in classes if row["clasificacion_oficial"] == "DS01"):
        errors.append("DS01 debe permanecer sin proyectos en esta entrega")
    if len(activities) != 459:
        errors.append("El resumen debe contener 153 actividades x 3 escenarios")
    if not materials or {row["escenario_id"] for row in materials} != SCENARIOS:
        errors.append("El resumen de materiales no cubre los tres escenarios")
    if not typologies or any(row["metodo_recuperacion_tipologia"] != "cruce exacto con maestro_presupuesto" for row in typologies):
        errors.append("La tipología no conserva el método de recuperación trazable")
    if coverage.get("clasificacion_proyecto") != 100 or coverage.get("representacion_DS01") != 0:
        errors.append("La cobertura de clasificación es inconsistente")
    if coverage.get("tipologia_consumo_origen") != 0 or not 0 < coverage.get("tipologia_consumo_recuperada", 0) <= 100:
        errors.append("El diagnóstico de recuperación de tipología es inconsistente")
    report_text = report.read_text(encoding="utf-8")
    if "No se ajustaron modelos" not in report_text or "sintéticos" not in report_text:
        errors.append("Faltan advertencias de alcance en el informe")
    if any("modelo" in p.name.lower() or "predic" in p.name.lower() for p in output.rglob("*") if p.is_file()):
        errors.append("Se encontraron productos de modelos no autorizados")

    if errors:
        raise ValueError("\n".join(errors))
    return (
        f"OK: {len(projects)} proyecto-escenario, {len(classes)} clasificación-escenario, "
        f"{len(activities)} actividad-escenario, {len(materials)} material-escenario y "
        f"{len(typologies)} tipología-escenario validados."
    )


if __name__ == "__main__":
    print(validar(Path(__file__).resolve().parents[2]))
