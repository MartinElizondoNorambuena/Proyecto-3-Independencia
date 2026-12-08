"""Pruebas independientes de cálculos y regresiones relevantes."""
from pathlib import Path
from decimal import Decimal
import importlib.util
import sys
import json
import os
import argparse
import tempfile
import shutil
import numpy as np
import pandas as pd

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--base', type=Path, default=Path(__file__).resolve().parents[1])
base = parser.parse_args().base.resolve()
sys.path.insert(0,str(base/'src/eda'))
from presto_criterios import evaluar, cargar_presto, sha256
out = base/'data/interim/eda'
raw = pd.read_csv(out/'presto_consolidado.csv',dtype=str)
df = cargar_presto(out/'presto_consolidado.csv')
checks = []
def check(name, condition):
    if not condition:
        raise AssertionError(name)
    checks.append(name)

# Decimal uses the source strings: independent of numpy floating comparisons.
for key,lhs,a,b,tol in [
    ('ct','Cantidad Total','Cantidad','N Viv. (Factor)','0.01'),
    ('it','Importe Total ($)','Importe ($)','N Viv. (Factor)','1'),
    ('i','Importe ($)','Cantidad','Precio Unit. ($)','1')]:
    decimal_ok = [abs(Decimal(x)-Decimal(y)*Decimal(z)) <= Decimal(tol) for x,y,z in raw[[lhs,a,b]].itertuples(index=False,name=None)]
    check('Comparación Decimal exacta por fila: '+key, np.array_equal(decimal_ok,evaluar(df,key).coincide.to_numpy()))

a = pd.read_csv(out/'verificacion_presto_derivadas.csv')
b = pd.read_csv(out/'eda_presto_08a_derivadas.csv')
pd.testing.assert_frame_equal(a,b)
checks.append('Resultados idénticos 18 y 24')
c = pd.read_csv(out/'diagnostico_importe_resumen.csv')
pd.testing.assert_frame_equal(c,b[b.clave_formula.eq('i')].reset_index(drop=True))
checks.append('Resultados idénticos 19 y 24')

detail = df
bins = pd.read_csv(out/'eda_presto_04b_numericas_bins.csv')
for col, sub in bins.groupby('variable'):
    check('Histograma completo: '+col,sub.conteo.sum()==detail[col].gt(0).sum())
    check('Intervalos positivos: '+col,(sub.bin_sup>sub.bin_inf).all())
corr = pd.read_csv(out/'eda_presto_07a_correlaciones.csv').set_index('variable')
check('Pearson principal incluye todas las filas', np.isclose(corr.loc['Precio Unit. ($)','Importe ($)'], detail['Precio Unit. ($)'].corr(detail['Importe ($)']),atol=0.00005))
pref = pd.read_csv(out/'eda_presto_12_prefijos_cod_partida.csv')
check('Prefijos conservan todas las filas',pref.filas.sum()==len(df))
check('Prefijos conservan todos los montos',np.isclose(pref.importe_total.sum(),df['Importe Total ($)'].sum()))
check('Sin prefijo no desaparece', '<SIN_PREFIJO>' in pref.prefijo.values)

# Missing values must remain non-evaluable, never a match or discrepancy.
sample = df.head(4).copy()
sample.loc[sample.index[0],'Cantidad'] = np.nan
e = evaluar(sample,'i')
check('Nulo fuera de denominador y conteos',not e.valido.iloc[0] and not e.coincide.iloc[0] and not e.difiere.iloc[0])
sample.loc[sample.index[1],'Cantidad'] = 1.2345
check('Precisión incompatible no prueba redondeo',not evaluar(sample,'i').escenario_evaluable.iloc[1])
sample.loc[sample.index[2],['Cantidad','Precio Unit. ($)','Importe ($)']] = [0,100,0]
check('Cero válido se evalúa',evaluar(sample,'i').coincide.iloc[2])

spec = importlib.util.spec_from_file_location('eda24',base/'src/eda/24_eda_presto.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
temporary = tempfile.TemporaryDirectory(prefix='presto_test_')
scratch = Path(temporary.name)
module.OUT_DIR=scratch
module.ARCHIVO_REPORT=scratch/'report.csv'
pd.DataFrame({'archivo':['existe','falta']}).to_csv(module.ARCHIVO_REPORT,index=False)
module.sec13_lectura_archivos(pd.DataFrame({'archivo_origen':['existe','extra']}),[])
files = pd.read_csv(scratch/'eda_presto_13_lectura_archivos.csv')
check('Archivo faltante aparece una vez',len(files)==3 and files.archivo.nunique()==3)
module.sec04b_numericas_bins(pd.DataFrame({c:[2.,2.,2.,2.,0.,np.nan] for c in module.NUMERICAS}),[])
constant = pd.read_csv(scratch/'eda_presto_04b_numericas_bins.csv')
check('Histogramas constantes conservan positivos',constant.groupby('variable').conteo.sum().eq(4).all())
check('Cramér caso una fila no divide por cero',np.isfinite(module.cramers_v(pd.Series(['a']),pd.Series(['b']))))
manifest = json.loads((out/'eda_presto_manifest.json').read_text(encoding='utf-8'))
for filename,digest in manifest['tablas'].items():
    check('Integridad tabla: '+filename,sha256(out/filename)==digest)
# El informe debe rechazar tablas alteradas antes de publicar una versión nueva.
spec25 = importlib.util.spec_from_file_location('reporte25',base/'src/eda/25_eda_presto_reporte.py')
report = importlib.util.module_from_spec(spec25)
spec25.loader.exec_module(report)
shutil.copytree(out,scratch/'eda')
report.IN_DIR = scratch/'eda'
report.OUT_DIR = scratch/'report'
victim = report.IN_DIR/'eda_presto_08a_derivadas.csv'
original = victim.read_bytes()
try:
    victim.write_bytes(original+b'\n')
    try:
        report.main()
    except ValueError as exc:
        check('Informe rechaza tablas alteradas', 'Tabla modificada' in str(exc))
    else:
        raise AssertionError('El informe aceptó una tabla alterada')
finally:
    victim.write_bytes(original)
units = pd.read_csv(out/'eda_presto_15_numericas_por_unidad.csv')
for variable in ['Cantidad','Cantidad Total','Precio Unit. ($)']:
    check('Grupos por unidad conservan conteos: '+variable, units[units.variable.eq(variable)].n_validos.sum()==detail[variable].notna().sum())
    correct=True
    for row in units[units.variable.eq(variable)].itertuples(index=False):
        mask=detail.Unidad.isna() if pd.isna(row.Unidad) else detail.Unidad.eq(row.Unidad)
        values=detail.loc[mask,variable].dropna().to_numpy()
        expected=np.percentile(values,[25,50,75]) if len(values) else [np.nan]*3
        correct &= np.allclose([row.q1,row.mediana,row.q3],expected,equal_nan=True)
    check('Cuartiles independientes por unidad: '+variable,correct)
boxes=pd.read_csv(out/'eda_presto_15_importe_por_tipo.csv')
check('Cajas conservan conteos por tipo', boxes.n_validos.sum()==detail['Importe ($)'].notna().sum())
correct=True
for row in boxes.itertuples(index=False):
    values=detail.loc[detail.Tipo.eq(row.Tipo),'Importe ($)'].dropna().to_numpy()
    q1,med,q3=np.percentile(values,[25,50,75])
    inner=values[(values>=q1-1.5*(q3-q1))&(values<=q3+1.5*(q3-q1))]
    correct &= np.allclose([row.q1,row.mediana,row.q3,row.bigote_inf,row.bigote_sup],[q1,med,q3,inner.min(),inner.max()])
check('Cajas y bigotes contrastados con datos fuente',correct)
outliers=pd.read_csv(out/'eda_presto_02c_outliers.csv')
for row in outliers.itertuples(index=False):
    x=df[row.variable].dropna().to_numpy()
    q1,q3=np.percentile(x,[25,75]); iqr=q3-q1
    outside=(x<q1-1.5*iqr)|(x>q3+1.5*iqr)
    extreme=(x<q1-3*iqr)|(x>q3+3*iqr)
    check('Atípicos leves y extremos independientes: '+row.variable, row.n_leves==np.sum(outside & ~extreme) and row.n_extremos==np.sum(extreme) and row.n_leves+row.n_extremos==row.n_outliers)
log_outliers=pd.read_csv(out/'eda_presto_02d_outliers_log.csv')
for row in log_outliers.itertuples(index=False):
    x=df.loc[df[row.variable].gt(0),row.variable].dropna().to_numpy()
    log_x=np.log(x)
    q1,q3=np.percentile(log_x,[25,75]); iqr=q3-q1
    outside=(log_x<q1-1.5*iqr)|(log_x>q3+1.5*iqr)
    extreme=(log_x<q1-3*iqr)|(log_x>q3+3*iqr)
    check('Atípicos logarítmicos independientes: '+row.variable,
          row.n_positivos==len(x) and row.n_leves==np.sum(outside & ~extreme) and row.n_extremos==np.sum(extreme))
dictionary=pd.read_csv(out/'eda_presto_16_diccionario.csv')
check('Diccionario cubre cada variable una vez',dictionary.variable.tolist()==df.columns.tolist())
(base/'reports/validacion_presto.json').write_text(json.dumps({'pruebas_correctas':len(checks),'pruebas':checks},ensure_ascii=False,indent=2),encoding='utf-8')
print(f'OK: {len(checks)} verificaciones, incluyendo Decimal en las {len(df):,} filas para cada fórmula.')

temporary.cleanup()
