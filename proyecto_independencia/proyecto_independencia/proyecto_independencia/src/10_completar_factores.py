"""
Completa los factores N Viv. para TODOS los proyectos.

REGLA DE MATCH:
  - Hoja con sufijo ~2  → matchea con tipología PAREO
  - Hoja sin sufijo     → matchea con tipología CASA o nombre exacto
  - Fallback: coincidencia por substring + heurística
"""
from pathlib import Path
import pandas as pd
import numpy as np
import re

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "data" / "raw" / "Proyecto 03"
OUT = ROOT / "data" / "interim" / "factores_encontrados.csv"


PROYECTOS = [
    {"nombre": "Batalla de Lircay II",
     "presto": BASE / "DS19" / "Recursos_TALCA - BATALLA DE LIRCAY II - 296 VIV CONTROL.xlsx",
     "batalla": BASE / "DS19" / "Batalla-296.xlsx"},
    {"nombre": "Parque Bicentenario V",
     "presto": BASE / "DS19" / "Recursos_TALCA - PARQUE BICENTENARIO V - 202 VIV.xlsx",
     "batalla": BASE / "DS19" / "Bicentenario V 202.xlsx"},
    {"nombre": "Brisas de Pencahue",
     "presto": BASE / "DS49" / "Recursos_PENCAHUE - BRISAS DE PENCAHUE - 199 VIV DS49 - VALIDACIN SBANA.xlsx",
     "batalla": BASE / "DS49" / "Pencahue-199.xlsx"},
    {"nombre": "Brisas de Loncomilla",
     "presto": BASE / "DS49" / "Recursos_SAN JAVIER - BRISAS DE LONCOMILLA - 525 VIV - DS49 V2.xlsx",
     "batalla": BASE / "DS49" / "San_javier-525.xlsx"},
    {"nombre": "Parque Bellavista III",
     "presto": BASE / "INMB" / "Recursos_CURICO - PARQUE BELLAVISTA III - 30 VIV.xlsx",
     "batalla": BASE / "INMB" / "bellavista-30.xlsx"},
    {"nombre": "Viñedos de Rauquen",
     "presto": BASE / "INMB" / "Recursos_CURICO - VIEDOS DE RAUQUEN - 55 VIV.xlsx",
     "batalla": BASE / "INMB" / "Rauquen-55.xlsx"},
    {"nombre": "Parque San Valentín II",
     "presto": BASE / "INMB" / "Recursos_TALCA - CONDOMINIO PARQUE SAN VALENTIN II - 38 VIV.xlsx",
     "batalla": BASE / "INMB" / "San_valentin_38.xlsx"},
]


def cargar_batalla(ruta, hoja):
    df = pd.read_excel(ruta, sheet_name=hoja, header=None, dtype=str)
    df = df.reindex(columns=range(6), fill_value="")
    df.columns = ["recurso", "descripcion", "unidad", "cantidad", "validacion", "observacion"]
    df["cantidad_num"] = pd.to_numeric(df["cantidad"], errors="coerce").fillna(0)
    df["recurso"] = df["recurso"].astype(str).str.strip()
    df = df[
        (df["recurso"] != "") &
        (~df["recurso"].str.lower().isin(["nan", "none", "recurso"]))
    ]
    return df.groupby("recurso")["cantidad_num"].sum()


def normalizar(s):
    """Normaliza quitando espacios, mayúsculas, y sufijo ~N si existe."""
    s = str(s).upper().strip()
    s = re.sub(r"\s+", " ", s)
    s = re.sub(r"~\d+$", "", s)
    return s


def tiene_sufijo_2(hoja):
    """Detecta si la hoja tiene sufijo ~2 (o ~N)."""
    return bool(re.search(r"~\d+$", str(hoja).strip()))


def match_tipologia(hoja_batalla, presto):
    """
    Estrategia de match:
      1. Si la hoja tiene sufijo ~2 → prioriza tipologías con PAREO.
      2. Si no tiene sufijo ~2 → prioriza tipologías con CASA (o sin PAREO).
      3. Fallback: match contra columna 'Capitulo' (macrocategoría).
    """
    hoja_norm = normalizar(hoja_batalla)
    con_sufijo = tiene_sufijo_2(hoja_batalla)

    # --- Intento 1: contra 'Capitulos' ---
    candidatos = []
    for tip in presto["Capitulos"].dropna().unique().tolist():
        tip_upper = str(tip).upper().strip()
        tip_norm = normalizar(tip)

        # Condición base: coincidencia por substring
        if hoja_norm in tip_norm or tip_norm in hoja_norm:
            base_score = min(len(hoja_norm), len(tip_norm)) / max(len(hoja_norm), len(tip_norm))

            # Bonus según correspondencia esperada
            es_pareo = "PAREO" in tip_upper
            es_casa = "CASA" in tip_upper

            if con_sufijo:
                # ~2 → debe ser PAREO
                bonus = 1.0 if es_pareo else 0.0
            else:
                # Sin sufijo → debe ser CASA (o al menos no PAREO)
                if es_casa:
                    bonus = 1.0
                elif not es_pareo:
                    bonus = 0.5
                else:
                    bonus = 0.0

            candidatos.append((tip, base_score + bonus))

    if candidatos:
        candidatos.sort(key=lambda x: -x[1])
        mejor = candidatos[0][0]
        presto_filt = presto[presto["Capitulos"].astype(str) == mejor]
        return ("Capitulos", mejor, candidatos[0][1], presto_filt, candidatos)

    # --- Intento 2: contra 'Capitulo' (macrocategoría) ---
    candidatos = []
    for cap in presto["Capitulo"].dropna().unique().tolist():
        cap_norm = normalizar(cap)
        if hoja_norm in cap_norm or cap_norm in hoja_norm:
            score = min(len(hoja_norm), len(cap_norm)) / max(len(hoja_norm), len(cap_norm))
            candidatos.append((cap, score))

    if candidatos:
        candidatos.sort(key=lambda x: -x[1])
        mejor = candidatos[0][0]
        presto_filt = presto[presto["Capitulo"].astype(str) == mejor]
        return ("Capitulo", mejor, candidatos[0][1], presto_filt, candidatos)

    return (None, None, 0.0, None, [])


def evaluar_ratio(presto_por_codigo, bat_por_codigo):
    comunes = presto_por_codigo.index.intersection(bat_por_codigo.index)
    if len(comunes) == 0:
        return None
    ratios = []
    for c in comunes:
        cp = float(presto_por_codigo[c])
        cb = float(bat_por_codigo[c])
        if cb > 0:
            ratios.append(cp / cb)
    if len(ratios) < 5:
        return None
    ratios = np.array(ratios)
    med = float(np.median(ratios))
    std = float(ratios.std())
    cv = std / med if med > 0 else 999
    return {"n_comunes": len(comunes), "mediana": med, "std": std, "cv": cv}


def safe_str(v, largo=None):
    if pd.isna(v):
        return "—"
    s = str(v)
    if largo:
        s = s[:largo]
    return s


def main():
    resultados = []

    for proy in PROYECTOS:
        print(f"\n{'='*100}")
        print(f"PROYECTO: {proy['nombre']}")
        print(f"{'='*100}")

        try:
            presto = pd.read_excel(proy["presto"], sheet_name="Recursos")
        except Exception as e:
            print(f"  ❌ Error leyendo Presto: {e}")
            continue

        xls = pd.ExcelFile(proy["batalla"])
        for hoja in xls.sheet_names:
            bat_por_codigo = cargar_batalla(proy["batalla"], hoja)
            col_match, mejor, score, presto_filt, candidatos = match_tipologia(hoja, presto)

            if mejor is None:
                print(f"\n    🏠 {hoja:<28} → ❌ SIN MATCH")
                resultados.append({
                    "proyecto": proy["nombre"], "hoja_batalla": hoja,
                    "col_match": None, "tipologia_presto": None,
                    "n_comunes": 0, "ratio_mediano": None, "cv": None,
                    "veredicto": "SIN MATCH", "candidatos": "",
                })
                continue

            presto_por_codigo = presto_filt.groupby("Codigo")["Cantidad Total"].sum()
            r = evaluar_ratio(presto_por_codigo, bat_por_codigo)

            if r is None:
                print(f"\n    🏠 {hoja:<28} ↔ {mejor:<32} [{col_match}] → ❌ Sin comunes")
                resultados.append({
                    "proyecto": proy["nombre"], "hoja_batalla": hoja,
                    "col_match": col_match, "tipologia_presto": mejor,
                    "n_comunes": 0, "ratio_mediano": None, "cv": None,
                    "veredicto": "SIN COMUNES",
                    "candidatos": "; ".join([f"{t}({s:.2f})" for t, s in candidatos[:3]]),
                })
                continue

            if r["cv"] < 0.05:
                veredicto = "✅ EXCELENTE"
            elif r["cv"] < 0.15:
                veredicto = "🟢 BUENO"
            elif r["cv"] < 0.40:
                veredicto = "🟡 REGULAR"
            else:
                veredicto = "🔴 MALO"

            print(f"\n    🏠 {hoja:<28} ↔ {mejor:<32} [{col_match}]")
            print(f"       comunes={r['n_comunes']:>4}  ratio_mediano={r['mediana']:>8.2f}  cv={r['cv']:.3f}  {veredicto}")

            resultados.append({
                "proyecto": proy["nombre"], "hoja_batalla": hoja,
                "col_match": col_match, "tipologia_presto": mejor,
                "n_comunes": r["n_comunes"],
                "ratio_mediano": round(r["mediana"], 3),
                "cv": round(r["cv"], 4),
                "veredicto": veredicto,
                "candidatos": "; ".join([f"{t}({s:.2f})" for t, s in candidatos[:3]]),
            })

    df = pd.DataFrame(resultados)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(OUT, index=False, encoding="utf-8-sig")

    print(f"\n\n{'='*110}")
    print("RESUMEN FINAL")
    print(f"{'='*110}")
    print(f"\nTotal pares (proyecto, hoja): {len(df)}")
    print(f"\nPor veredicto:")
    for v, c in df["veredicto"].value_counts().items():
        print(f"  {v:<20} → {c:>3}")

    print(f"\nTodos los factores encontrados:")
    print(f"  {'Proyecto':<25} | {'Hoja Batalla':<25} | {'Match en':<10} | {'Tipología':<32} | {'N Viv.':>8} | {'CV':>6}")
    print(f"  {'-'*25}-+-{'-'*25}-+-{'-'*10}-+-{'-'*32}-+-{'-'*8}-+-{'-'*6}")
    for _, r in df.iterrows():
        proyecto = safe_str(r["proyecto"], 25)
        hoja = safe_str(r["hoja_batalla"], 25)
        col = safe_str(r["col_match"], 10)
        tip = safe_str(r["tipologia_presto"], 32)
        ratio = f"{r['ratio_mediano']:.2f}" if pd.notna(r["ratio_mediano"]) else "—"
        cv = f"{r['cv']:.3f}" if pd.notna(r["cv"]) else "—"
        print(f"  {proyecto:<25} | {hoja:<25} | {col:<10} | {tip:<32} | {ratio:>8} | {cv:>6}")

    print(f"\n✅ Guardado en: {OUT}")


if __name__ == "__main__":
    main()
