"""
Genera el diccionario de variables para cada formato de base de datos.

Salidas:
  - data/processed/diccionario_presto.csv    (16 variables)
  - data/processed/diccionario_batalla.csv   (6 variables)
"""
from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "data" / "processed"


# ⬇️ Limpieza de caracteres que rompen visores CSV simples
def limpiar_para_csv(texto: str) -> str:
    """Reemplaza caracteres que rompen visores CSV simples.
    
    - Comillas dobles (") → comillas simples dobles ('')
    - Saltos de línea     → espacio
    """
    if not isinstance(texto, str):
        return texto
    return texto.replace('"', "''").replace("\n", " ").replace("\r", " ")


# ============================================================
# DICCIONARIO FORMATO PRESTO
# Fuente: Recursos_*.xlsx → hoja 'Recursos'
# Origen: exportación de Presto (software de presupuestos)
# Unidad de fila: un recurso dentro de una partida dentro de una tipología
# ============================================================
PRESTO = [
    {
        "variable": "Tipo",
        "tipo_dato": "Categórica nominal",
        "descripcion": "Categoría general del recurso.",
        "valores_ejemplo": "Material | Mano de Obra | Maquinas | Otros",
        "rol": "Clasificación",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "",
    },
    {
        "variable": "Familia",
        "tipo_dato": "Categórica nominal",
        "descripcion": "Familia del recurso, codificada con prefijo alfabético.",
        "valores_ejemplo": "CCA | CMA | CYS | COM | CMX | CAR | CFI | CPE | CTO | DZ1 | AMA",
        "rol": "Clasificación",
        "derivada_de": "",
        "referencia_data_brief": "[5] Stević & Merima (2021)",
        "nota": "86 familias únicas verificadas en el consolidado Presto.",
    },
    {
        "variable": "Capitulo",
        "tipo_dato": "Categórica nominal",
        "descripcion": "Macrocategoría del proyecto. Nivel 1 de la jerarquía del Presto.",
        "valores_ejemplo": "VIVIENDAS | URBANIZACION | LOCAL COMERCIAL | SEDE SOCIAL | RESUPRE",
        "rol": "Clasificación",
        "derivada_de": "",
        "referencia_data_brief": "[3] Castillo Rodríguez et al. (2022)",
        "nota": "Se usa para separar viviendas de obras anexas y urbanización.",
    },
    {
        "variable": "Capitulos",
        "tipo_dato": "Categórica nominal",
        "descripcion": "Tipología o subcapítulo dentro de un Capítulo. Nivel 2 de la jerarquía.",
        "valores_ejemplo": "PAREO PRAGA II | CASA QUILLAY | PAREO QUILLAY | CASA MAITEN | AGUA POTABLE LOTEO",
        "rol": "Clasificación",
        "derivada_de": "",
        "referencia_data_brief": "[6] Limbong et al. (2013)",
        "nota": "La tipología principal del proyecto vive aquí.",
    },
    {
        "variable": "Agrupacion",
        "tipo_dato": "Categórica nominal",
        "descripcion": "Grupo de partidas dentro de una tipología. Nivel 3 de la jerarquía.",
        "valores_ejemplo": "OBRAS PREVIAS | FUNDACION CORRIDA | ALBAÑILERIA | TABIQUE | PINTURA",
        "rol": "Clasificación",
        "derivada_de": "",
        "referencia_data_brief": "[3] Castillo Rodríguez et al. (2022)",
        "nota": "Presenta 5.57% de nulos (2,402 filas), probablemente correspondientes a partidas sin agrupación asignada.",
    },
    {
        "variable": "Cod. Partida",
        "tipo_dato": "ID / texto",
        "descripcion": "Código único de la partida de obra.",
        "valores_ejemplo": "ECO000804 | URB000276 | RES000008",
        "rol": "Llave compuesta",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "Prefijo ECO = partida de edificación; URB = urbanización; RES = resumen. 2,414 códigos únicos. Cruce con Batalla: 1,384 partidas coinciden (98.51%).",
    },
    {
        "variable": "Partida",
        "tipo_dato": "Texto",
        "descripcion": "Nombre de la partida de obra.",
        "valores_ejemplo": "TRAZADO Y NIVELES (2 USOS) | ESCARPE Y EMPAREJAMIENTO",
        "rol": "Descriptiva",
        "derivada_de": "",
        "referencia_data_brief": "[3] Castillo Rodríguez et al. (2022)",
        "nota": "",
    },
    # ⬇️ ACTUALIZADO
    {
        "variable": "Codigo",
        "tipo_dato": "ID / texto",
        "descripcion": "Código único del recurso dentro de la partida.",
        "valores_ejemplo": "CCA.213.15 | DZ1.304.2 | AMA.278.9 | CMX.234.107",
        "rol": "Llave compuesta",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "Permite cruzar con Batalla (columna 'Recurso'). VERIFICADO: 3,285 códigos únicos; 917 coinciden al 100% con los recursos de Batalla y 939/939 coinciden en Unidad. Cruce global Presto↔Batalla: 99.10% de cobertura.",
    },
    {
        "variable": "Descripcion",
        "tipo_dato": "Texto",
        "descripcion": "Nombre del recurso (material, mano de obra, máquina).",
        "valores_ejemplo": 'CLAVO CORRIENTE 2 1/2" | PINO 1x4x3.20 | HORMIGON G10',
        "rol": "Descriptiva",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "",
    },
    {
        "variable": "Cantidad",
        "tipo_dato": "Numérica continua",
        "descripcion": "Cantidad del recurso por unidad base de la partida.",
        "valores_ejemplo": "1.76 | 15.84 | 0.4 | 88",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[6] Limbong et al. (2013)",
        "nota": "Campo confiable. Base para calcular Cantidad Total. 13% de filas con Cantidad = 0 (partidas no aplicadas a alguna tipología).",
    },
    {
        "variable": "Unidad",
        "tipo_dato": "Categórica",
        "descripcion": "Unidad de medida del recurso.",
        "valores_ejemplo": "KG | UN | M3 | M2 | ML | Tira | Global | Saco | Galón | HR | PL",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "Requiere homologación entre fuentes (Etapa 01). Detectadas variantes tipográficas (Día/Dia, m2/M2) a normalizar en EDA.",
    },
    {
        "variable": "Precio Unit. ($)",
        "tipo_dato": "Numérica continua",
        "descripcion": "Precio unitario del recurso en pesos chilenos (CLP).",
        "valores_ejemplo": "985 | 1440 | 70525 | 35000",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[8] Kar & Jha (2021)",
        "nota": "Precio listado. NO usar para recalcular Importe en materiales a granel (ver nota de 'Importe ($)').",
    },
    {
        "variable": "Importe ($)",
        "tipo_dato": "Numérica continua",
        "descripcion": "Costo total del recurso en la partida, antes del factor N Viv.",
        "valores_ejemplo": "1734 | 22810 | 4752",
        "rol": "Cuantitativa canónica",
        "derivada_de": "Presto aplica factores internos de merma/rendimiento (NO recalcular como Cantidad × Precio Unit.)",
        "referencia_data_brief": "[8] Kar & Jha (2021)",
        "nota": "HALLAZGO: 12% de filas difieren de Cantidad × Precio Unit. Concentrado en materiales a granel (galón, tineta, PL, tambor, rollo, KG, tira, saco); prácticamente nulo en Mano de Obra (0.26%) y Maquinas (0.84%). Es una regla de Presto, no un error. USAR ESTE CAMPO como fuente de verdad para todos los análisis de costo.",
    },
    {
        "variable": "N Viv. (Factor)",
        "tipo_dato": "Numérica discreta",
        "descripcion": "Número de viviendas de esa tipología según criterio interno de Constructora Independencia: un pareo completo cuenta como una unidad y cada departamento como una vivienda.",
        "valores_ejemplo": "43 | 38 | 29 | 37 | 2 | 91 | 185 | 25 | 3",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[6] Limbong et al. (2013), [7] Widhiawati et al. (2022)",
        "nota": "Coincide con el ratio Presto/Batalla confirmado en el catálogo canónico. Varía por tipología (Capitulos) dentro de un mismo archivo, no es único por proyecto. No multiplicar pareos por dos ni sumar factores repetidos en filas de recursos. Excluir equipamiento del conteo residencial; los factores faltantes quedan pendientes, no equivalen a cero.",
    },
    {
        "variable": "Cantidad Total",
        "tipo_dato": "Numérica continua",
        "descripcion": "Cantidad del recurso a nivel proyecto completo.",
        "valores_ejemplo": "75.68 | 681.12 | 54.18",
        "rol": "Cuantitativa derivada",
        "derivada_de": "Cantidad × N Viv. (Factor)",
        "referencia_data_brief": "[6] Limbong et al. (2013)",
        "nota": "Verificado: coincide 100% con la fórmula en las 43,158 filas del consolidado.",
    },
    {
        "variable": "Importe Total ($)",
        "tipo_dato": "Numérica continua",
        "descripcion": "Costo total del recurso a nivel proyecto completo.",
        "valores_ejemplo": "74545 | 980813 | 3821045",
        "rol": "Cuantitativa derivada",
        "derivada_de": "Importe ($) × N Viv. (Factor)",
        "referencia_data_brief": "[8] Kar & Jha (2021)",
        "nota": "Base para priorización tipo ABC (Etapa 04). Verificado: coincide 91.31% (el resto arrastra el desvío de Importe).",
    },
]


# ============================================================
# DICCIONARIO FORMATO BATALLA
# Fuente: Batalla-NNN.xlsx, Rauquen-55.xlsx, bellavista-30.xlsx, San_valentin_38.xlsx
# Origen: extracto de validación interna por tipología
# Unidad de fila: un recurso o partida dentro de una tipología
# ============================================================
BATALLA = [
    # ⬇️ ACTUALIZADO
    {
        "variable": "Recurso",
        "tipo_dato": "ID / texto",
        "descripcion": "Código del recurso o de la partida, según el tipo de fila.",
        "valores_ejemplo": "CCA.213.15 | ECO000804 | DS49000289 | EST000396",
        "rol": "Llave",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "MEZCLA DOS TIPOS DE CÓDIGOS: (a) Recursos con familia Presto (CCA, CMA, DZ, etc.) = 917 códigos únicos, coinciden 100% con 'Codigo' de Presto; (b) Partidas (ECO, DS, EST, URB) = 1,405 códigos únicos, coinciden 98.51% con 'Cod. Partida' de Presto. Cobertura total Presto↔Batalla: 99.10% (2,301 de 2,322 códigos). Los 21 restantes son familias C97/C98/C99 no presentes en las hojas 'Recursos'.",
    },
    {
        "variable": "Descripción",
        "tipo_dato": "Texto",
        "descripcion": "Nombre del recurso o partida.",
        "valores_ejemplo": 'CLAVO CORRIENTE 2 1/2" | TRAZADO Y NIVELES (2 USOS)',
        "rol": "Descriptiva",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "",
    },
    # ⬇️ ACTUALIZADO
    {
        "variable": "Unidad",
        "tipo_dato": "Categórica",
        "descripcion": "Unidad de medida del recurso.",
        "valores_ejemplo": "KG | UN | M3 | M2 | ML | Tira | Global | Saco",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[4] Ren, Anumba & Tah (2011)",
        "nota": "VERIFICADO: coincide 939/939 (100%) con la Unidad de Presto para los recursos comunes. Presenta 2 nulos de 23,035 filas (0.01%).",
    },
    {
        "variable": "Cantidad",
        "tipo_dato": "Numérica continua",
        "descripcion": "Cantidad del recurso por unidad base de la partida.",
        "valores_ejemplo": "1.76 | 15.84 | 0.4 | 88",
        "rol": "Cuantitativa",
        "derivada_de": "",
        "referencia_data_brief": "[6] Limbong et al. (2013)",
        "nota": "Coincide con la Cantidad del Presto para los mismos códigos.",
    },
    {
        "variable": "Validación",
        "tipo_dato": "Categórica (3 valores posibles)",
        "descripcion": "Estado de validación del recurso dentro de la partida.",
        "valores_ejemplo": "MATERIAL VALIDADO | MATERIAL CAMBIO DE PARTIDA | N/A NO APLICA EN PARTIDA",
        "rol": "Cualitativa de control",
        "derivada_de": "",
        "referencia_data_brief": "No aparece en la literatura revisada; columna interna de la empresa",
        "nota": "En la muestra aparece 100% vacía (0 de 23,035 valores no vacíos). Brecha a levantar en Etapa 01.",
    },
    {
        "variable": "Observación",
        "tipo_dato": "Texto",
        "descripcion": "Comentario libre del validador.",
        "valores_ejemplo": "(vacío en la muestra)",
        "rol": "Cualitativa de control",
        "derivada_de": "",
        "referencia_data_brief": "No aparece en la literatura revisada; columna interna de la empresa",
        "nota": "En la muestra aparece 100% vacía (0 de 23,035 valores no vacíos). Brecha a levantar en Etapa 01.",
    },
]


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    df_presto = pd.DataFrame(PRESTO)
    df_batalla = pd.DataFrame(BATALLA)

    # Limpiar caracteres problemáticos para visores CSV
    for col in df_presto.columns:
        df_presto[col] = df_presto[col].map(limpiar_para_csv)
    for col in df_batalla.columns:
        df_batalla[col] = df_batalla[col].map(limpiar_para_csv)

    out_presto = OUT_DIR / "diccionario_presto.csv"
    out_batalla = OUT_DIR / "diccionario_batalla.csv"

    df_presto.to_csv(out_presto, index=False, encoding="utf-8-sig")
    df_batalla.to_csv(out_batalla, index=False, encoding="utf-8-sig")

    print("=" * 80)
    print("DICCIONARIO DE VARIABLES — GENERADO")
    print("=" * 80)

    print(f"\n📄 Formato PRESTO ({len(df_presto)} variables):")
    for _, r in df_presto.iterrows():
        print(f"   • {r['variable']:<22} [{r['tipo_dato']}]")

    print(f"\n📄 Formato BATALLA ({len(df_batalla)} variables):")
    for _, r in df_batalla.iterrows():
        print(f"   • {r['variable']:<22} [{r['tipo_dato']}]")

    print(f"\n✅ Guardado en:")
    print(f"   {out_presto}")
    print(f"   {out_batalla}")


if __name__ == "__main__":
    main()
