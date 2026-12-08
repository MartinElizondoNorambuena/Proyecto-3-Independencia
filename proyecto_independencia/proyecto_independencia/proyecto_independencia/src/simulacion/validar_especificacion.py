"""Valida la especificación; no genera datos ni modifica fuentes."""
import json
from pathlib import Path


def validar(root):
    config = root / "config" / "simulacion"
    bases_doc = json.loads((config / "bases.json").read_text(encoding="utf-8"))
    variables_doc = json.loads((config / "variables.json").read_text(encoding="utf-8"))
    reglas_doc = json.loads((config / "reglas.json").read_text(encoding="utf-8"))
    parametros_doc = json.loads((config / "parametros.json").read_text(encoding="utf-8"))
    bases = bases_doc["bases"]
    variables = variables_doc["variables"]
    reglas = reglas_doc["reglas"]
    parametros = parametros_doc["parametros"]
    errores = []

    def unicos(registros, campo):
        valores = [r.get(campo) for r in registros]
        if any(not v for v in valores) or len(valores) != len(set(valores)):
            errores.append(f"{campo}: hay valores vacíos o duplicados")
        return set(valores)

    base_ids = unicos(bases, "base_id")
    variable_ids = unicos(variables, "variable_id")
    unicos(reglas, "regla_id")
    unicos(parametros, "parametro_id")
    campos_base = {"base_id", "nombre", "estado", "fuente", "granularidad", "clave_primaria", "proposito", "limitacion"}
    campos_variable = {"variable_id", "bases", "tipo", "unidad", "origen", "definicion", "regla_generacion", "uso_eda", "respaldo", "parametro_estado"}
    campos_regla = {"regla_id", "categoria", "enunciado", "bases_afectadas", "verificacion", "fundamento", "referencias", "texto_dashboard", "limitacion"}
    campos_parametro = {"parametro_id", "nombre", "categoria", "estado", "variables_afectadas", "valor", "unidad", "escenario", "rango_permitido", "fuente", "justificacion"}
    for b in bases:
        faltan = campos_base - b.keys()
        if faltan:
            errores.append(f"{b.get('base_id')}: faltan {sorted(faltan)}")
        if not b.get("clave_primaria"):
            errores.append(f"{b.get('base_id')}: clave primaria vacía")
    for v in variables:
        faltan = campos_variable - v.keys()
        if faltan:
            errores.append(f"{v.get('variable_id')}: faltan {sorted(faltan)}")
        desconocidas = set(v.get("bases", [])) - base_ids
        if desconocidas:
            errores.append(f"{v.get('variable_id')}: bases desconocidas {sorted(desconocidas)}")
        if not v.get("respaldo"):
            errores.append(f"{v.get('variable_id')}: respaldo vacío")
    for r in reglas:
        faltan = campos_regla - r.keys()
        if faltan:
            errores.append(f"{r.get('regla_id')}: faltan {sorted(faltan)}")
        desconocidas = set(r.get("bases_afectadas", [])) - base_ids
        if desconocidas:
            errores.append(f"{r.get('regla_id')}: bases desconocidas {sorted(desconocidas)}")
    categorias_parametro = {"dato_empresa", "derivado", "supuesto_escenario"}
    variables_parametrizadas = set()
    for p in parametros:
        faltan = campos_parametro - p.keys()
        if faltan:
            errores.append(f"{p.get('parametro_id')}: faltan {sorted(faltan)}")
        if p.get("categoria") not in categorias_parametro:
            errores.append(f"{p.get('parametro_id')}: categoría de parámetro inválida")
        desconocidas = set(p.get("variables_afectadas", [])) - variable_ids
        if desconocidas:
            errores.append(f"{p.get('parametro_id')}: variables desconocidas {sorted(desconocidas)}")
        variables_parametrizadas.update(p.get("variables_afectadas", []))
        if not p.get("fuente") or not p.get("justificacion") or not p.get("rango_permitido"):
            errores.append(f"{p.get('parametro_id')}: trazabilidad incompleta")
    pendientes_variables = {v["variable_id"] for v in variables if v["parametro_estado"].startswith("pendiente")}
    sin_parametro = pendientes_variables - variables_parametrizadas
    if sin_parametro:
        errores.append(f"Variables pendientes sin parámetro explícito: {sorted(sin_parametro)}")
    if parametros_doc.get("criterio_prioridad") != ["dato_empresa", "derivado", "supuesto_escenario"]:
        errores.append("La prioridad de parametrización debe ser empresa, derivado y escenario")
    if len(variables) < 30 or len(reglas) < 10:
        errores.append("La especificación no tiene cobertura mínima esperada")
    if "avance_observado_pct" not in variable_ids or "cantidad_observada_proxy_periodo" not in variable_ids:
        errores.append("Faltan variables de la pregunta estadística principal")
    if errores:
        raise ValueError("\n".join(errores))
    pendientes = sum(v["parametro_estado"].startswith("pendiente") for v in variables)
    configurados = sum(p["valor"] is not None for p in parametros)
    return f"OK: {len(bases)} bases, {len(variables)} variables, {len(reglas)} reglas, {len(parametros)} parámetros configurados; {pendientes} variables requieren calibración futura con datos reales y {configurados} parámetros tienen valor explícito para la simulación."


if __name__ == "__main__":
    print(validar(Path(__file__).resolve().parents[2]))
