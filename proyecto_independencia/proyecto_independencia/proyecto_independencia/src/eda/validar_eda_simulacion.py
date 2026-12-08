"""Valida los productos del EDA descriptivo de las bases simuladas."""
import csv
from pathlib import Path


EXPECTED_TABLES = {
    "inventario_bases.csv",
    "duplicados.csv",
    "nulos.csv",
    "controles_consistencia.csv",
    "distribuciones.csv",
    "trazabilidad.csv",
    "resumen_escenarios.csv",
    "comparacion_cantidades.csv",
    "avance_consumo_periodo.csv",
    "correlaciones_descriptivas.csv",
}
EXPECTED_FIGURES = {
    "lead_time_escenarios.png",
    "cantidades_escenarios_control.png",
    "avance_consumo_ejemplo.png",
}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def validar(root):
    tables = root / "data" / "processed" / "eda_simulacion"
    report = root / "reports" / "eda_simulacion"
    figures = report / "figures"
    errors = []

    missing_tables = EXPECTED_TABLES - {p.name for p in tables.glob("*.csv")}
    missing_figures = EXPECTED_FIGURES - {p.name for p in figures.glob("*.png")}
    if missing_tables:
        errors.append(f"Faltan tablas: {sorted(missing_tables)}")
    if missing_figures:
        errors.append(f"Faltan figuras: {sorted(missing_figures)}")
    diagnostic = report / "DIAGNOSTICO_EDA_SIMULACION.md"
    if not diagnostic.exists():
        errors.append("Falta el informe diagnóstico")
    if errors:
        raise ValueError("\n".join(errors))

    checks = read_csv(tables / "controles_consistencia.csv")
    if not checks or any(row["estado"] != "OK" for row in checks):
        errors.append("Existen controles de consistencia pendientes")

    duplicates = read_csv(tables / "duplicados.csv")
    if any(int(row["filas_duplicadas"]) != 0 for row in duplicates):
        errors.append("Existen duplicados en llaves declaradas")

    nulls = read_csv(tables / "nulos.csv")
    if any(row["es_clave"].lower() == "true" and int(row["nulos"]) != 0 for row in nulls):
        errors.append("Existen nulos en columnas de llave")

    trace = read_csv(tables / "trazabilidad.csv")
    if {row["escenario"] for row in trace} != {"favorable", "base", "adverso"}:
        errors.append("La trazabilidad no contiene los tres escenarios")
    required_complete = [
        "actividades_con_avance_pct",
        "flujos_presupuesto_con_orden_pct",
        "ordenes_con_recepcion_pct",
        "recepciones_con_entrada_pct",
        "cobertura_consumo_media_pct",
    ]
    if any(abs(float(row[column]) - 100.0) > 1e-6 for row in trace for column in required_complete):
        errors.append("La trazabilidad estructural esperada no alcanza 100%")
    if any(not 0 <= float(row["salidas_vinculadas_actividad_pct"]) <= 100 for row in trace):
        errors.append("La vinculación de salidas está fuera de 0-100%")

    correlations = read_csv(tables / "correlaciones_descriptivas.csv")
    if len(correlations) != 27:
        errors.append("Se esperaban 27 correlaciones descriptivas (3 escenarios x 9 proyectos)")
    if any("simulación" not in row["advertencia"] for row in correlations):
        errors.append("Falta la advertencia de simulación en las correlaciones")

    output_names = {p.name.lower() for p in tables.rglob("*") if p.is_file()}
    if any("modelo" in name or "predic" in name for name in output_names):
        errors.append("El EDA contiene productos de modelos no autorizados")

    if errors:
        raise ValueError("\n".join(errors))
    return (
        f"OK: {len(EXPECTED_TABLES)} tablas, {len(EXPECTED_FIGURES)} figuras, "
        f"{len(checks)} controles y {len(correlations)} asociaciones descriptivas validadas."
    )


if __name__ == "__main__":
    print(validar(Path(__file__).resolve().parents[2]))
