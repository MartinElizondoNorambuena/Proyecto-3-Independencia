"""
Verificación final del cruce Presto ↔ Batalla.

Separa Batalla en "recursos" y "partidas", y verifica:
  - Recursos Batalla ↔ Codigo Presto
  - Partidas Batalla ↔ Cod. Partida Presto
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
    if pd.isna(codigo):
        return ""
    m = re.match(r"^([A-Z]+)", str(codigo).strip().upper())
    return m.group(1) if m else ""


def main():
    df_b = pd.read_csv(BATALLA, encoding="utf-8-sig", dtype=object, low_memory=False)
    df_p = pd.read_csv(PRESTO, encoding="utf-8-sig", dtype=object, low_memory=False)

    df_b["Recurso"] = df_b["Recurso"].astype(str).str.strip()
    df_p["Codigo"] = df_p["Codigo"].astype(str).str.strip()
    df_p["Cod. Partida"] = df_p["Cod. Partida"].astype(str).str.strip()

    # Clasificar Batalla
    familias = set(df_p["Familia"].dropna().astype(str).str.strip().unique())
    df_b["prefijo"] = df_b["Recurso"].map(extraer_prefijo)
    df_b["es_recurso"] = df_b["prefijo"].isin(familias)
    df_b["es_partida"] = ~df_b["es_recurso"]

    # Universos únicos
    recursos_b = set(df_b.loc[df_b["es_recurso"], "Recurso"].unique())
    partidas_b = set(df_b.loc[df_b["es_partida"], "Recurso"].unique())
    codigos_p = set(df_p["Codigo"].unique())
    codpart_p = set(df_p["Cod. Partida"].unique())

    # --- 1. Recursos Batalla ↔ Codigo Presto --------------------------
    sep("1. RECURSOS BATALLA ↔ Código PRESTO")
    comunes_r = recursos_b & codigos_p
    solo_r = recursos_b - codigos_p
    print(f"Recursos únicos en Batalla : {len(recursos_b):,}")
    print(f"Códigos únicos en Presto   : {len(codigos_p):,}")
    print(f"\n✅ Coinciden    : {len(comunes_r):,}  ({100*len(comunes_r)/len(recursos_b):.2f}% de Batalla)")
    print(f"⚠ Solo Batalla  : {len(solo_r):,}")
    if solo_r:
        print(f"\n   Ejemplos solo en Batalla:")
        for c in sorted(solo_r)[:20]:
            print(f"      {c}")

    # --- 2. Partidas Batalla ↔ Cod. Partida Presto -------------------
    sep("2. PARTIDAS BATALLA ↔ Cod. Partida PRESTO")
    comunes_p = partidas_b & codpart_p
    solo_p = partidas_b - codpart_p
    print(f"Partidas únicas en Batalla : {len(partidas_b):,}")
    print(f"Cod. Partida únicos Presto : {len(codpart_p):,}")
    print(f"\n✅ Coinciden    : {len(comunes_p):,}  ({100*len(comunes_p)/len(partidas_b):.2f}% de Batalla)")
    print(f"⚠ Solo Batalla  : {len(solo_p):,}")

    if solo_p:
        print(f"\n   Distribución por prefijo de las 'solo Batalla':")
        pref_solo = pd.Series([extraer_prefijo(c) for c in solo_p])
        for p, n in pref_solo.value_counts().items():
            print(f"      {p:<10} {n:>5}")

        print(f"\n   Ejemplos solo en Batalla:")
        for c in sorted(solo_p)[:20]:
            print(f"      {c}")

    # --- 3. Inspección de los EST y DZ ------------------------------
    sep("3. INSPECCIÓN: EST y DZ")
    for prefijo in ["EST", "DZ"]:
        sub = df_b[df_b["prefijo"] == prefijo]
        print(f"\n   {prefijo}: {len(sub):,} filas")
        print(f"   Códigos únicos: {sub['Recurso'].nunique()}")
        print(f"   Ejemplos:")
        for c in sub["Recurso"].dropna().unique()[:10]:
            print(f"      {c}")
        print(f"   ¿Aparecen en Presto Codigo?     {(set(sub['Recurso']) & codigos_p).__len__()} códigos")
        print(f"   ¿Aparecen en Presto Cod.Partida? {(set(sub['Recurso']) & codpart_p).__len__()} códigos")

    # --- 4. Cobertura total -----------------------------------------
    sep("4. COBERTURA TOTAL")
    cubiertos = comunes_r | comunes_p
    total_b = recursos_b | partidas_b
    print(f"Códigos únicos en Batalla (todos)  : {len(total_b):,}")
    print(f"✅ Con match en Presto             : {len(cubiertos):,}")
    print(f"⚠ Sin match                        : {len(total_b - cubiertos):,}")
    print(f"\nCobertura real: {100*len(cubiertos)/len(total_b):.2f}%")

    sep("✅ VERIFICACIÓN FINAL COMPLETA")


if __name__ == "__main__":
    main()
