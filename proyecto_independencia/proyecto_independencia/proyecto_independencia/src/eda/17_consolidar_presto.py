"""
Consolida todos los archivos Presto (Recursos_*.xlsx) en un único CSV.

Entrada:
  - data/raw/Proyecto 03/**/Recursos_*.xlsx
  - Hoja esperada: 'Recursos'

Salida:
  - data/interim/eda/presto_consolidado.csv
  - data/interim/eda/presto_consolidado_reporte.csv
"""
from pathlib import Path
import pandas as pd

BASE = Path(__file__).resolve().parents[2]

RAW_DIR = BASE / "data" / "raw" / "Proyecto 03"
OUT_DIR = BASE / "data" / "interim" / "eda"

PATRON = "Recursos_*.xlsx"
HOJA_PRESTOS = "Recursos"
EXCLUIR_EN_NOMBRE = ["SIN DATOS"]


def es_valido(ruta: Path) -> bool:
    """Excluye archivos que no deben entrar al consolidado."""
    nombre = ruta.name.upper()
    return not any(x.upper() in nombre for x in EXCLUIR_EN_NOMBRE)


def leer_presto(ruta: Path) -> pd.DataFrame | None:
    """Lee la hoja 'Recursos' de un archivo Presto."""
    try:
        df = pd.read_excel(ruta, sheet_name=HOJA_PRESTOS, dtype=object)
    except Exception as e:
        print(f"   ❌ ERROR leyendo {ruta.name}: {type(e).__name__}: {e}")
        return None

    # Normalizar nombres de columnas (strip)
    df.columns = [str(c).strip() for c in df.columns]

    # Agregar columnas de trazabilidad
    df["archivo_origen"] = ruta.name
    df["subcarpeta"] = ruta.parent.relative_to(RAW_DIR).as_posix()
    return df


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    print("=" * 100)
    print("CONSOLIDACIÓN PRESTOS — Recursos_*.xlsx")
    print("=" * 100)

    archivos = sorted(RAW_DIR.rglob(PATRON))
    archivos = [a for a in archivos if es_valido(a)]

    if not archivos:
        print(f"\n⚠ No se encontraron archivos {PATRON} en {RAW_DIR}")
        return

    print(f"\n📂 Archivos encontrados: {len(archivos)}\n")

    dfs = []
    reporte = []

    for i, ruta in enumerate(archivos, 1):
        rel = ruta.relative_to(RAW_DIR).as_posix()
        print(f"[{i}/{len(archivos)}] {rel}")
        df = leer_presto(ruta)
        if df is None:
            reporte.append({
                "archivo": ruta.name,
                "subcarpeta": str(ruta.parent.relative_to(RAW_DIR)),
                "filas": 0,
                "columnas": 0,
                "estado": "❌ ERROR",
            })
            continue

        print(f"   ✅ {df.shape[0]} filas × {df.shape[1]} columnas")
        dfs.append(df)
        reporte.append({
            "archivo": ruta.name,
            "subcarpeta": str(ruta.parent.relative_to(RAW_DIR)),
            "filas": df.shape[0],
            "columnas": df.shape[1],
            "estado": "✅ OK",
        })

    if not dfs:
        print("\n❌ No se pudo consolidar ningún archivo.")
        return

    # Concatenar
    consolidado = pd.concat(dfs, ignore_index=True, sort=False)

    # Guardar
    out_consolidado = OUT_DIR / "presto_consolidado.csv"
    out_reporte = OUT_DIR / "presto_consolidado_reporte.csv"

    consolidado.to_csv(out_consolidado, index=False, encoding="utf-8-sig")
    pd.DataFrame(reporte).to_csv(out_reporte, index=False, encoding="utf-8-sig")

    # Reporte final
    print("\n" + "=" * 100)
    print("RESUMEN")
    print("=" * 100)
    print(f"\n📊 Filas totales       : {len(consolidado):,}")
    print(f"📊 Columnas totales    : {len(consolidado.columns)}")
    print(f"📊 Archivos consolidados: {len(dfs)}")

    print(f"\n📋 Columnas del consolidado:")
    for c in consolidado.columns:
        print(f"   • {c}")

    print(f"\n📁 Distribución por subcarpeta:")
    if "subcarpeta" in consolidado.columns:
        for sc, n in consolidado["subcarpeta"].value_counts().items():
            print(f"   • {sc:<40} {n:>6} filas")

    print(f"\n💾 Guardado en:")
    print(f"   {out_consolidado}")
    print(f"   {out_reporte}")


if __name__ == "__main__":
    main()
