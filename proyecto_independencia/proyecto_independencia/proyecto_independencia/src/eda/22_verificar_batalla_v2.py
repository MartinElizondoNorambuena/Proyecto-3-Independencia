"""
Verificación 2.0 del consolidado Batalla.

- Cruce completo con Presto (todos los códigos)
- Clasificación correcta por Familia de Presto
- Análisis de recurrencias
- Comparación de unidades
"""
from pathlib import Path
import pandas as pd
import re

BASE = Path(__file__).resolve().parents[2]
IN_DIR = BASE / "data" / "interim" / "eda"
BATALLA = IN_DIR / "batalla_consolidado.csv"
PRESTO = IN_DIR / "presto_consolidado.csv"


def sep(t):
    print("\n" + "=" * 100)
    print(t)
    print("=" * 100)


def extraer_prefijo(codigo) -> str:
    """Extrae el prefijo alfabético antes del primer punto o dígito."""
    if pd.isna(codigo):
        return ""
    s = str(codigo).strip().upper()
    m = re.match(r"^([A-Z]+)", s)
    return m.group(1) if m else ""


def main():
    df_b = pd.read_csv(BATALLA, encoding="utf-8-sig", dtype=object, low_memory=False)
    df_p = pd.read_csv(PRESTO, encoding="utf-8-sig", dtype=object, low_memory=False)

    df_b["Recurso"] = df_b["Recurso"].astype(str).str.strip()
    df_p["Codigo"] = df_p["Codigo"].astype(str).str.strip()

    # --- 1. Cruce completo ------------------------------------------
    sep("1. CRUCE COMPLETO BATALLA ↔ PRESTO")
    cod_b = set(df_b["Recurso"].dropna().unique())
    cod_p = set(df_p["Codigo"].dropna().unique())

    comunes = cod_b & cod_p
    solo_b = cod_b - cod_p
    solo_p = cod_p - cod_b

    print(f"Códigos únicos en Batalla : {len(cod_b):,}")
    print(f"Códigos únicos en Presto  : {len(cod_p):,}")
    print(f"\n✅ En AMBOS               : {len(comunes):,}  ({100*len(comunes)/len(cod_b):.2f}% de Batalla)")
    print(f"⚠ Solo en Batalla         : {len(solo_b):,}  ({100*len(solo_b)/len(cod_b):.2f}%)")
    print(f"⚠ Solo en Presto          : {len(solo_p):,}")

    # Guardar los "solo en Batalla" para inspección
    df_solo_b = pd.DataFrame({"Recurso_solo_batalla": sorted(solo_b)})
    df_solo_b["prefijo"] = df_solo_b["Recurso_solo_batalla"].map(extraer_prefijo)
    df_solo_b.to_csv(IN_DIR / "verificacion_batalla_solo_en_batalla.csv",
                     index=False, encoding="utf-8-sig")

    print(f"\n   Distribución de prefijos en 'solo Batalla' (top 20):")
    for pref, n in df_solo_b["prefijo"].value_counts().head(20).items():
        print(f"      {pref:<8} {n:>5}")

    # --- 2. Clasificación por Familia real de Presto ----------------
    sep("2. CLASIFICACIÓN POR FAMILIA REAL DE PRESTO")

    familias_presto = set(df_p["Familia"].dropna().astype(str).str.strip().unique())
    print(f"Familias únicas en Presto (columna Familia): {len(familias_presto):,}")
    print(f"   Ejemplos: {sorted(list(familias_presto))[:15]}")

    df_b["prefijo"] = df_b["Recurso"].map(extraer_prefijo)
    prefijos_batalla = set(df_b["prefijo"].unique()) - {""}

    print(f"\nPrefijos únicos en Batalla: {len(prefijos_batalla):,}")

    en_familia = prefijos_batalla & familias_presto
    no_en_familia = prefijos_batalla - familias_presto

    print(f"\n✅ Prefijos que SÍ son familia Presto : {len(en_familia):,}")
    print(f"⚠ Prefijos que NO son familia Presto : {len(no_en_familia):,}")

    if no_en_familia:
        print(f"\n   Prefijos no clasificados (con frecuencia en Batalla):")
        conteo = df_b[df_b["prefijo"].isin(no_en_familia)]["prefijo"].value_counts()
        for p, n in conteo.head(30).items():
            print(f"      {p:<10} {n:>6}")

    # --- 3. Análisis de recurrencias ---------------------------------
    sep("3. RECURRENCIAS (mismo Recurso en la misma hoja)")
    g = df_b.groupby(["archivo_origen", "hoja_origen", "Recurso"]).size()
    print(f"\nTotal combinaciones únicas (arch+hoja+recurso): {len(g):,}")
    print(f"Recursos que aparecen 1 vez                   : {(g == 1).sum():,}")
    print(f"Recursos que aparecen 2-5 veces               : {((g >= 2) & (g <= 5)).sum():,}")
    print(f"Recursos que aparecen 6-10 veces              : {((g >= 6) & (g <= 10)).sum():,}")
    print(f"Recursos que aparecen > 10 veces              : {(g > 10).sum():,}")
    print(f"\nMáximo de ocurrencias                         : {g.max()}")

    # --- 4. Comparación de unidades ----------------------------------
    sep("4. COMPARACIÓN DE UNIDADES (Presto vs Batalla para códigos comunes)")

    # Unidad en Presto por código (moda)
    unidad_p = (df_p[df_p["Codigo"].isin(comunes)]
                .groupby("Codigo")["Unidad"].agg(lambda x: x.mode().iloc[0] if len(x.mode()) else None))

    # Unidad en Batalla por código (moda)
    unidad_b = (df_b[df_b["Recurso"].isin(comunes)]
                .groupby("Recurso")["Unidad"].agg(lambda x: x.mode().iloc[0] if len(x.mode()) else None))

    comparacion = pd.DataFrame({
        "unidad_presto": unidad_p,
        "unidad_batalla": unidad_b,
    }).dropna()

    comparacion["coincide"] = comparacion["unidad_presto"].str.upper().str.strip() == \
                              comparacion["unidad_batalla"].str.upper().str.strip()

    print(f"Códigos comunes comparables: {len(comparacion):,}")
    print(f"✅ Unidad coincide         : {comparacion['coincide'].sum():,}")
    print(f"❌ Unidad difiere          : {(~comparacion['coincide']).sum():,}")

    if (~comparacion["coincide"]).sum() > 0:
        print(f"\n   Ejemplos de discrepancias:")
        dif = comparacion[~comparacion["coincide"]].head(15)
        print(dif.to_string())

    comparacion.to_csv(IN_DIR / "verificacion_batalla_unidades_comparadas.csv",
                       encoding="utf-8-sig")

    sep("✅ VERIFICACIÓN 2.0 COMPLETA")


if __name__ == "__main__":
    main()
