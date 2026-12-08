"""
Consolida todos los archivos Batalla en un único CSV.

Cada archivo Batalla tiene MÚLTIPLES hojas, una por tipología.
Cada hoja tiene:
  - Filas 0-N: metadata (título, leyenda de validación)
  - Fila X:    headers reales (contiene 'Recurso')
  - Filas X+1+: datos

Entrada:
  - data/raw/Proyecto 03/**/*.xlsx (archivos que NO son Presto)

Salida:
  - data/interim/eda/batalla_consolidado.csv
  - data/interim/eda/batalla_consolidado_reporte.csv
"""
from pathlib import Path
import pandas as pd

BASE = Path(__file__).resolve().parents[2]
RAW_DIR = BASE / "data" / "raw" / "Proyecto 03"
OUT_DIR = BASE / "data" / "interim" / "eda"

COLUMNAS_ESPERADAS = {
    "recurso", "descripción", "descripcion",
    "unidad", "cantidad", "validación", "validacion",
    "observación", "observacion",
}

EXCLUIR_PREFIJOS = ["Recursos_", "FormatoTipo"]
EXCLUIR_EN_NOMBRE = ["SIN DATOS"]

MAX_BUSQUEDA_HEADER = 20  # buscar el header en las primeras 20 filas


def es_archivo_batalla(ruta: Path) -> bool:
    nombre = ruta.name
    if any(nombre.startswith(p) for p in EXCLUIR_PREFIJOS):
        return False
    if any(x.upper() in nombre.upper() for x in EXCLUIR_EN_NOMBRE):
        return False
    return True


def detectar_fila_header(df_crudo: pd.DataFrame) -> int | None:
    """Busca la fila que contiene 'Recurso' en la primera columna."""
    for i in range(min(MAX_BUSQUEDA_HEADER, len(df_crudo))):
        val = str(df_crudo.iloc[i, 0]).strip().lower()
        if val == "recurso":
            return i
    return None


def parece_hoja_batalla(df: pd.DataFrame) -> bool:
    cols = {str(c).strip().lower() for c in df.columns}
    matches = len(cols & COLUMNAS_ESPERADAS)
    return matches >= 3


def leer_hoja(ruta: Path, hoja: str) -> pd.DataFrame | None:
    # 1. Leer SIN header para detectar dónde están los headers reales
    try:
        df_crudo = pd.read_excel(ruta, sheet_name=hoja, header=None, dtype=object)
    except Exception as e:
        print(f"      ❌ ERROR leyendo: {type(e).__name__}: {e}")
        return None

    if df_crudo.empty:
        return None

    # 2. Detectar la fila del header
    fila_header = detectar_fila_header(df_crudo)
    if fila_header is None:
        return None  # no parece Batalla

    # 3. Re-leer usando esa fila como header
    df = pd.read_excel(ruta, sheet_name=hoja, header=fila_header, dtype=object)

    if df.empty:
        return None

    df.columns = [str(c).strip() for c in df.columns]

    if not parece_hoja_batalla(df):
        return None

    # 4. Eliminar filas vacías (por si quedan al final)
    df = df.dropna(how="all").reset_index(drop=True)

    # 5. Agregar metadata de trazabilidad
    df["archivo_origen"] = ruta.name
    df["subcarpeta"] = ruta.parent.relative_to(RAW_DIR).as_posix()
    df["hoja_origen"] = hoja
    return df


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    print("=" * 100)
    print("CONSOLIDACIÓN BATALLA")
    print("=" * 100)

    todos = sorted(RAW_DIR.rglob("*.xlsx"))
    candidatos = [a for a in todos if es_archivo_batalla(a)]

    print(f"\n📂 Archivos .xlsx totales      : {len(todos)}")
    print(f"📂 Excluidos (Presto/SIN DATOS): {len(todos) - len(candidatos)}")
    print(f"📂 Candidatos Batalla          : {len(candidatos)}\n")

    dfs = []
    reporte = []

    for i, ruta in enumerate(candidatos, 1):
        rel = ruta.relative_to(RAW_DIR).as_posix()
        print(f"[{i}/{len(candidatos)}] {rel}")

        try:
            xl = pd.ExcelFile(ruta)
            hojas = xl.sheet_names
        except Exception as e:
            print(f"   ❌ No se pudo abrir: {type(e).__name__}: {e}")
            reporte.append({
                "archivo": ruta.name, "hoja": "(no abierto)",
                "filas": 0, "columnas": 0, "estado": "❌ ERROR APERTURA",
            })
            continue

        print(f"   Hojas: {hojas}")

        for hoja in hojas:
            df = leer_hoja(ruta, hoja)
            if df is None:
                reporte.append({
                    "archivo": ruta.name, "hoja": hoja,
                    "filas": 0, "columnas": 0,
                    "estado": "⏭ no parece Batalla",
                })
                continue

            print(f"      ✅ {hoja:<30} {df.shape[0]:>6} filas × {df.shape[1]} col")
            dfs.append(df)
            reporte.append({
                "archivo": ruta.name, "hoja": hoja,
                "filas": df.shape[0], "columnas": df.shape[1],
                "estado": "✅ OK",
            })

    if not dfs:
        print("\n❌ No se consolidó ninguna hoja.")
        return

    consolidado = pd.concat(dfs, ignore_index=True, sort=False)

    out_consolidado = OUT_DIR / "batalla_consolidado.csv"
    out_reporte = OUT_DIR / "batalla_consolidado_reporte.csv"

    consolidado.to_csv(out_consolidado, index=False, encoding="utf-8-sig")
    pd.DataFrame(reporte).to_csv(out_reporte, index=False, encoding="utf-8-sig")

    print("\n" + "=" * 100)
    print("RESUMEN")
    print("=" * 100)
    print(f"\n📊 Filas totales         : {len(consolidado):,}")
    print(f"📊 Columnas totales      : {len(consolidado.columns)}")
    print(f"📊 Hojas consolidadas    : {len(dfs)}")

    print(f"\n📋 Columnas del consolidado:")
    for c in consolidado.columns:
        print(f"   • {c}")

    print(f"\n📁 Distribución por archivo:")
    if "archivo_origen" in consolidado.columns:
        for a, n in consolidado["archivo_origen"].value_counts().items():
            print(f"   • {a:<55} {n:>7,} filas")

    print(f"\n💾 Guardado en:")
    print(f"   {out_consolidado}")
    print(f"   {out_reporte}")


if __name__ == "__main__":
    main()
