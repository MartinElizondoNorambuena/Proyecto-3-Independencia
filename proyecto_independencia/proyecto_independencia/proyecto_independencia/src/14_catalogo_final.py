"""
Catálogo canónico FINAL — enriquecido con factores reales por proyecto.
CORREGIDO: filtra por (proyecto, hoja, tipologia) en factores_encontrados.csv.
"""
from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "data" / "raw" / "Proyecto 03"
FACTORES = ROOT / "data" / "interim" / "factores_encontrados.csv"
OUT = ROOT / "data" / "processed" / "catalogo_canonico_final.csv"


# Mapeo: archivo → nombre del proyecto (para cruzar con factores_encontrados.csv)
NOMBRE_PROYECTO = {
    "Batalla-296.xlsx": "Batalla de Lircay II",
    "Bicentenario V 202.xlsx": "Parque Bicentenario V",
    "Pencahue-199.xlsx": "Brisas de Pencahue",
    "San_javier-525.xlsx": "Brisas de Loncomilla",
    "bellavista-30.xlsx": "Parque Bellavista III",
    "Rauquen-55.xlsx": "Viñedos de Rauquen",
    "San_valentin_38.xlsx": "Parque San Valentín II",
}

# ============================================================
# HOJAS ACTIVAS — (archivo, hoja, tipologia, col_match, categoria)
# El proyecto se resuelve con NOMBRE_PROYECTO
# ============================================================
HOJAS_ACTIVAS = [
    # DS19
    ("Batalla-296.xlsx", "PRAGA II", "PAREO PRAGA II", "Capitulos", "vivienda_pareada"),
    ("Batalla-296.xlsx", "MALAGA II", "PAREO MALAGA II", "Capitulos", "vivienda_pareada"),
    ("Batalla-296.xlsx", "DUBLIN", "PAREO DUBLIN", "Capitulos", "vivienda_pareada"),
    ("Batalla-296.xlsx", "TOLEDO II", "PAREO TOLEDO II", "Capitulos", "vivienda_pareada"),
    ("Batalla-296.xlsx", "PEUMO DS19", "CASA PEUMO DS19", "Capitulos", "vivienda_unica"),
    ("Bicentenario V 202.xlsx", "PRAGA II", "PAREO PRAGA II", "Capitulos", "vivienda_pareada"),
    ("Bicentenario V 202.xlsx", "MALAGA II", "PAREO MALAGA II", "Capitulos", "vivienda_pareada"),
    ("Bicentenario V 202.xlsx", "DUBLIN", "PAREO DUBLIN", "Capitulos", "vivienda_pareada"),
    ("Bicentenario V 202.xlsx", "TOLEDO II", "PAREO TOLEDO II", "Capitulos", "vivienda_pareada"),
    ("Bicentenario V 202.xlsx", "PEUMO DS19", "CASA PEUMO DS19", "Capitulos", "vivienda_unica"),
    # DS49
    ("Pencahue-199.xlsx", "QUILLAY", "CASA QUILLAY", "Capitulos", "vivienda_unica"),
    ("Pencahue-199.xlsx", "QUILLAY~2", "PAREO QUILLAY", "Capitulos", "vivienda_pareada"),
    ("Pencahue-199.xlsx", "QUILLAY 20 UF", "PAREO QUILLAY 20 UF", "Capitulos", "vivienda_pareada"),
    ("Pencahue-199.xlsx", "PEUMO 80 UF", "CASA PEUMO 80 UF", "Capitulos", "vivienda_unica"),
    ("San_javier-525.xlsx", "MAITEN", "CASA MAITEN", "Capitulos", "vivienda_unica"),
    ("San_javier-525.xlsx", "MAITEN~2", "PAREO MAITEN", "Capitulos", "vivienda_pareada"),
    ("San_javier-525.xlsx", "MAITEN AMPLIADA", "PAREO MAITEN AMPLIADA", "Capitulos", "vivienda_pareada"),
    ("San_javier-525.xlsx", "MAITEN 20 UF", "PAREO MAITEN 20 UF", "Capitulos", "vivienda_pareada"),
    ("San_javier-525.xlsx", "MAITEN PREFABRICADA", "PAREO MAITEN PREFABRICADA", "Capitulos", "vivienda_pareada"),
    ("San_javier-525.xlsx", "PEUMO 80 UF", "CASA PEUMO 80 UF", "Capitulos", "vivienda_unica"),
    ("San_javier-525.xlsx", "SEDE SOCIAL 101,25 M2", "SEDE SOCIAL 101,25 M2", "Capitulos", "equipamiento"),
    # INMB
    ("bellavista-30.xlsx", "MALAGA II", "PAREO MALAGA II", "Capitulos", "vivienda_pareada"),
    ("bellavista-30.xlsx", "TOLEDO II", "PAREO TOLEDO II", "Capitulos", "vivienda_pareada"),
    ("Rauquen-55.xlsx", "LOCAL COMERCIAL", "LOCAL COMERCIAL", "Capitulo", "equipamiento"),
    ("Rauquen-55.xlsx", "PRAGA II", "PAREO PRAGA II", "Capitulos", "vivienda_pareada"),
    ("Rauquen-55.xlsx", "MALAGA II", "PAREO MALAGA II", "Capitulos", "vivienda_pareada"),
    ("San_valentin_38.xlsx", "LISBOA", "CASA LISBOA", "Capitulos", "vivienda_unica"),
    ("San_valentin_38.xlsx", "MOSCU", "CASA MOSCU", "Capitulos", "vivienda_unica"),
]


# Serie histórica por archivo; no equivale a clasificación oficial confirmada del maestro
SERIE_POR_ARCHIVO = {
    "Batalla-296.xlsx": "DS19",
    "Bicentenario V 202.xlsx": "DS19",
    "Recursos_TALCA - BATALLA DE LIRCAY II - 296 VIV CONTROL.xlsx": "DS19",
    "Recursos_TALCA - PARQUE BICENTENARIO V - 202 VIV.xlsx": "DS19",
    "Pencahue-199.xlsx": "DS49",
    "San_javier-525.xlsx": "DS49",
    "Recursos_PENCAHUE - BRISAS DE PENCAHUE - 199 VIV DS49 - VALIDACIN SBANA.xlsx": "DS49",
    "Recursos_SAN JAVIER - BRISAS DE LONCOMILLA - 525 VIV - DS49 V2.xlsx": "DS49",
    "Recursos_TALCA - HACIENDA LA ESMERALDA - EDIFICIO HACIENDA IV 87 DEPTOS.xlsx": "Departamentos",
    "Recursos_CURICO - EDIFICIO DON SEBASTIAN DE RAQUEN 126 DEPTOS.xlsx": "Departamentos",
    "Recursos_CURICO - PARQUE BELLAVISTA III - 30 VIV.xlsx": "INMB",
    "Recursos_CURICO - VIEDOS DE RAUQUEN - 55 VIV.xlsx": "INMB",
    "Recursos_TALCA - CONDOMINIO PARQUE SAN VALENTIN II - 38 VIV.xlsx": "INMB",
    "bellavista-30.xlsx": "INMB",
    "Rauquen-55.xlsx": "INMB",
    "San_valentin_38.xlsx": "INMB",
}


HOJAS_PRESTO = [
    "Recursos_TALCA - BATALLA DE LIRCAY II - 296 VIV CONTROL.xlsx",
    "Recursos_TALCA - PARQUE BICENTENARIO V - 202 VIV.xlsx",
    "Recursos_PENCAHUE - BRISAS DE PENCAHUE - 199 VIV DS49 - VALIDACIN SBANA.xlsx",
    "Recursos_SAN JAVIER - BRISAS DE LONCOMILLA - 525 VIV - DS49 V2.xlsx",
    "Recursos_TALCA - HACIENDA LA ESMERALDA - EDIFICIO HACIENDA IV 87 DEPTOS.xlsx",
    "Recursos_CURICO - EDIFICIO DON SEBASTIAN DE RAQUEN 126 DEPTOS.xlsx",
    "Recursos_CURICO - PARQUE BELLAVISTA III - 30 VIV.xlsx",
    "Recursos_CURICO - VIEDOS DE RAUQUEN - 55 VIV.xlsx",
    "Recursos_TALCA - CONDOMINIO PARQUE SAN VALENTIN II - 38 VIV.xlsx",
]


HOJAS_DESCARTADAS = [
    ("DS49", "FormatoTipo_3619ff5e-5310-4882-b88d-8dc99148de45 (1).xlsx", "QUILLAY", "duplicado exacto de Pencahue-199"),
    ("DS49", "FormatoTipo_3619ff5e-5310-4882-b88d-8dc99148de45 (1).xlsx", "QUILLAY~2", "duplicado exacto de Pencahue-199"),
    ("DS49", "FormatoTipo_3619ff5e-5310-4882-b88d-8dc99148de45 (1).xlsx", "QUILLAY 20 UF", "duplicado exacto de Pencahue-199"),
    ("DS49", "FormatoTipo_3619ff5e-5310-4882-b88d-8dc99148de45 (1).xlsx", "PEUMO 80 UF", "duplicado exacto de Pencahue-199"),
    ("Departamentos", "Hacienda iv 87 (SIN DATOS).xlsx", "Sin modelos", "esqueleto vacío"),
    ("Departamentos", "rauqen 126 (SIN DATOS).xlsx", "Sin modelos", "esqueleto vacío"),
]


def buscar_factor(factores, nombre_proyecto, hoja, tipologia):
    """Busca el factor filtrando por (proyecto, hoja, tipologia)."""
    if nombre_proyecto is None:
        return None, None
    match = factores[
        (factores["proyecto"] == nombre_proyecto) &
        (factores["hoja_batalla"] == hoja) &
        (factores["tipologia_presto"] == tipologia)
    ]
    if len(match) == 0:
        return None, None
    return match.iloc[0]["ratio_mediano"], match.iloc[0]["cv"]


def resumir_viviendas(grupo):
    """Una observación por tipología; pareo completo = 1, departamento = 1.

    Resume solo tipologías residenciales representadas en el catálogo.
    Un factor ausente, inválido o duplicado deja el total pendiente.
    """
    categorias = ("vivienda_unica", "vivienda_pareada", "departamento")
    residencial = grupo[grupo["categoria"].isin(categorias)]
    if residencial.empty:
        return None
    if residencial["tipologia_presto"].isna().any() or residencial.duplicated("tipologia_presto").any():
        return None
    valores = pd.to_numeric(residencial["factor_n_viv"], errors="coerce")
    if valores.isna().any() or (valores < 0).any() or not valores.map(lambda x: float(x).is_integer()).all():
        return None
    return valores.sum()


def main():
    factores = pd.read_csv(FACTORES)

    registros = []

    # === HOJAS ACTIVAS (Batalla) ===
    for archivo, hoja, tipologia, col_match, categoria in HOJAS_ACTIVAS:
        serie = SERIE_POR_ARCHIVO.get(archivo, "?")
        nombre_proyecto = NOMBRE_PROYECTO.get(archivo)
        factor, cv = buscar_factor(factores, nombre_proyecto, hoja, tipologia)
        registros.append({
            "serie": serie, "archivo": archivo, "hoja": hoja,
            "formato": "Batalla", "rol": "validacion", "estado": "activo",
            "categoria": categoria, "tipologia_presto": tipologia,
            "col_match_presto": col_match,
            "factor_n_viv": factor, "cv_match": cv,
            "razon": "hoja activa",
        })

    # === HOJAS PRESTOS ===
    for archivo in HOJAS_PRESTO:
        serie = SERIE_POR_ARCHIVO.get(archivo, "?")
        registros.append({
            "serie": serie, "archivo": archivo, "hoja": "Recursos",
            "formato": "Presto", "rol": "base_madre", "estado": "activo",
            "categoria": "presupuesto", "tipologia_presto": None,
            "col_match_presto": None, "factor_n_viv": None, "cv_match": None,
            "razon": "presupuesto oficial del proyecto",
        })

    # === HOJAS DESCARTADAS ===
    for serie, archivo, hoja, razon in HOJAS_DESCARTADAS:
        estado = "vacio" if "vacío" in razon else "descartado"
        registros.append({
            "serie": serie, "archivo": archivo, "hoja": hoja,
            "formato": "Batalla", "rol": "validacion", "estado": estado,
            "categoria": "no_aplica", "tipologia_presto": None,
            "col_match_presto": None, "factor_n_viv": None, "cv_match": None,
            "razon": razon,
        })

    df = pd.DataFrame(registros)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(OUT, index=False, encoding="utf-8-sig")

    # === Reporte ===
    print("=" * 90)
    print("CATÁLOGO CANÓNICO FINAL")
    print("=" * 90)
    print(f"\nTotal de hojas registradas: {len(df)}")
    print(f"\nPor estado:")
    for e, c in df["estado"].value_counts().items():
        print(f"  {e:<15} → {c:>3}")
    print(f"\nPor categoría:")
    for cat, c in df["categoria"].value_counts().items():
        print(f"  {cat:<25} → {c:>3}")

    print(f"\n=== RESUMEN POR PROYECTO ===")
    activos_batalla = df[(df["estado"] == "activo") & (df["formato"] == "Batalla")]
    for archivo, grupo in activos_batalla.groupby("archivo"):
        total_viv = resumir_viviendas(grupo)
        print(f"\n  📄 {archivo}")
        print(f"     Hojas: {len(grupo)}")
        for _, r in grupo.iterrows():
            f = r["factor_n_viv"] if pd.notna(r["factor_n_viv"]) else "?"
            print(f"       • {r['hoja']:<25} [{r['categoria']:<18}] N={f}")
        print(f"     ---")
        total_texto = "PENDIENTE (revisar factores o tipologías)" if total_viv is None else f"{total_viv:g}"
        print(f"     N Viv. de tipologías residenciales catalogadas: {total_texto}")
        print("     Criterio interno: pareo completo = 1; departamento = 1; equipamiento excluido.")
        print("     Cobertura limitada al catálogo Batalla; no certifica el total completo del proyecto.")

    print(f"\n✅ Guardado en: {OUT}")


if __name__ == "__main__":
    main()
