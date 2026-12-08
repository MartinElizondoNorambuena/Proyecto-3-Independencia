"""Construye dashboard_unico.R a partir de los módulos validados.

El resultado contiene todo el código R, el CSS y el arranque de Shiny. Los CSV,
catálogos y el logo permanecen externos porque constituyen los datos del trabajo.
"""
from __future__ import annotations

import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def section(title: str, body: str) -> str:
    line = "# " + "=" * 78
    return f"{line}\n# {title}\n{line}\n\n{body.strip()}\n\n"


def css_as_r(path: Path) -> str:
    lines = path.read_text(encoding="utf-8").splitlines()
    quoted = ",\n  ".join(json.dumps(line, ensure_ascii=False) for line in lines)
    return f'estilos_dashboard <- paste(c(\n  {quoted}\n), collapse = "\\n")'


def main() -> None:
    current = (ROOT / "dashboard_unico.R").read_text(encoding="utf-8")
    marker = "# 03 · CARGA Y VALIDACIÓN DE LAS BASES"
    marker_at = current.index(marker)
    prefix_start = current.rfind("# " + "=" * 78, 0, marker_at)
    prefix = current[:prefix_start]
    prefix = prefix.replace(
        "No modifica data/raw ni entrena modelos estadísticos.",
        "No modifica data/raw. Las pruebas y la regresión usan datos simulados autorizados y se rotulan como demostración metodológica.",
    )

    loader = (ROOT / "src/eda/dashboard_cargar_datos.R").read_text(encoding="utf-8")
    filters = (ROOT / "src/eda/dashboard_filtros_globales.R").read_text(encoding="utf-8")
    final_module = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
    css = css_as_r(ROOT / "docs/dashboard_styles.css")
    app = (ROOT / "src/eda/dashboard_app.R").read_text(encoding="utf-8")
    app = app[app.index('datos <- cargar_datos_dashboard(".")'):]

    output = prefix
    output += section("03 · CARGA Y VALIDACIÓN DE LAS BASES", loader)
    output += section("04 · FILTROS GLOBALES", filters)
    output += section("05 · CINCO PESTAÑAS Y ANÁLISIS ESTADÍSTICOS", final_module)
    output += section("06 · ESTILOS VISUALES", css)
    output += section("07 · CONSTRUCCIÓN Y EJECUCIÓN DE LA APLICACIÓN", app)
    output += "# FIN DEL SCRIPT ÚNICO\n"
    (ROOT / "dashboard_unico.R").write_text(output, encoding="utf-8", newline="\n")
    print(f"OK: dashboard_unico.R generado ({len(output):,} caracteres).")


if __name__ == "__main__":
    main()
