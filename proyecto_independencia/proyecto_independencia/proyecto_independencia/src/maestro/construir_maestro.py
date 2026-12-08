"""Integra el maestro desde fuentes existentes, sin modificar data/raw.

Uso: python src/maestro/construir_maestro.py
Requiere openpyxl para lectura de originales. Salidas JSON y Markdown.
"""
import argparse
import ast
import csv
import hashlib
import json
import math
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path
from openpyxl import load_workbook


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def nombre_clave(value):
    return ''.join(c for c in unicodedata.normalize('NFD', value.casefold()) if unicodedata.category(c) != 'Mn').strip()


def csv_rows(path):
    with path.open(encoding='utf-8-sig', newline='') as f:
        return list(csv.DictReader(f))


def numero(value):
    if value is None or str(value).strip() == '':
        return None
    try:
        n = float(value)
    except (ValueError, TypeError):
        return None
    return n if math.isfinite(n) else None


def factor_unico(values):
    values = list(values)
    numbers = [numero(v) for v in values]
    if not numbers or any(n is None or n < 0 or not n.is_integer() for n in numbers):
        return None
    return int(numbers[0]) if len(set(numbers)) == 1 else None


def uid(prefix, *parts):
    key = json.dumps(parts, ensure_ascii=False)
    return prefix + hashlib.sha256(key.encode()).hexdigest()[:16]


def ranges(rows):
    result = []
    for n in sorted(rows):
        if result and n == result[-1][1] + 1:
            result[-1][1] = n
        else:
            result.append([n, n])
    return result


def integrar(root):
    sources = {}
    def fuente(rel):
        path = root / rel
        if rel not in sources:
            sources[rel] = {'fuente_id': uid('F-', rel), 'ruta': rel, 'sha256': sha(path)}
        return sources[rel]['fuente_id']
    def leer_json(rel):
        fuente(rel)
        return json.loads((root / rel).read_text(encoding='utf-8'))
    def leer_csv(rel):
        fuente(rel)
        return csv_rows(root / rel)

    projects = leer_json('config/maestro/proyectos.json')
    definitions = leer_json('config/maestro/variables.json')
    contract = leer_json('config/maestro/contrato.json')
    catalog = leer_csv('data/processed/catalogo_canonico_final.csv')
    factors = leer_csv('data/interim/factores_encontrados.csv')
    consolidated = leer_csv('data/interim/eda/presto_consolidado.csv')
    mapping_file = 'src/14_catalogo_final.py'
    fuente(mapping_file)
    tree = ast.parse((root / mapping_file).read_text(encoding='utf-8-sig'))
    mapping = next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign) and any(isinstance(t, ast.Name) and t.id == 'NOMBRE_PROYECTO' for t in n.targets))
    names = [nombre_clave(p['nombre']) for p in projects]
    if len(set(names)) != len(names):
        raise ValueError('Nombres de proyecto ambiguos')
    expected = {Path(p['archivo_presto']).name for p in projects}
    if {r['archivo_origen'] for r in consolidated} != expected:
        raise ValueError('Cobertura del consolidado distinta al registro de proyectos')

    groups = []
    project_results = []
    for p in projects:
        archivo = p['archivo_presto']
        if not (root / archivo).resolve().is_relative_to((root / 'data/raw').resolve()):
            raise ValueError('Fuente fuera de raw')
        source_id = fuente(archivo)
        wb = load_workbook(root / archivo, read_only=True, data_only=True)
        try:
            ws = wb['Recursos']
            iterator = ws.iter_rows(values_only=True)
            headers = [str(x).strip() if x is not None else '' for x in next(iterator)]
            if len(set(headers)) != len(headers):
                raise ValueError(f'Encabezados duplicados: {archivo}')
            for required in ('Capitulo', 'Capitulos', 'N Viv. (Factor)'):
                if required not in headers:
                    raise ValueError(f'Falta columna {required}: {archivo}')
            entries = defaultdict(list)
            raw_counter = Counter()
            for rownum, values in enumerate(iterator, 2):
                if all(v is None for v in values):
                    continue
                r = dict(zip(headers, values))
                key = (str(r.get('Capitulo') or ''), str(r.get('Capitulos') or ''))
                value = r.get('N Viv. (Factor)')
                entries[key].append((rownum, value))
                raw_counter[(key, numero(value))] += 1
        finally:
            wb.close()
        filtered = [r for r in consolidated if r['archivo_origen'] == Path(archivo).name]
        consolidated_counter = Counter(((r['Capitulo'], r['Capitulos']), numero(r['N Viv. (Factor)'])) for r in filtered)
        if raw_counter != consolidated_counter:
            raise ValueError(f'Original y consolidado difieren en grupos/factores: {archivo}')
        local = []
        for (chapter, name), rows in sorted(entries.items()):
            residencial = chapter.strip().upper() == 'VIVIENDAS'
            kind = 'vivienda_pareada' if name.startswith('PAREO ') else 'vivienda_unica' if name.startswith('CASA ') else 'pendiente'
            factor = factor_unico(v for _, v in rows)
            matches = [(i, c) for i, c in enumerate(catalog, 2) if c['estado'] == 'activo' and c['formato'] == 'Batalla' and nombre_clave(mapping.get(c['archivo'], '')) == nombre_clave(p['nombre']) and c['tipologia_presto'] == (name if c['col_match_presto'] == 'Capitulos' else chapter)]
            contrasts = []
            for csv_row, c in matches:
                source_matches = [(i, f) for i, f in enumerate(factors, 2) if nombre_clave(f['proyecto']) == nombre_clave(p['nombre']) and f['hoja_batalla'] == c['hoja'] and f['tipologia_presto'] == c['tipologia_presto'] and f['col_match'] == c['col_match_presto']]
                paths = list((root / 'data/raw').rglob(c['archivo']))
                if len(paths) != 1:
                    raise ValueError(f'Fuente Batalla ausente o ambigua: {c["archivo"]}')
                batalla_path = paths[0].relative_to(root).as_posix()
                contrasts.append({'catalogo_fila_csv': csv_row, 'factor_catalogo': numero(c['factor_n_viv']),
                                  'nombre_proyecto_catalogo': mapping[c['archivo']],
                                  'fuente_batalla_id': fuente(batalla_path), 'hoja_batalla': c['hoja'],
                                  'factores_filas_csv': [i for i, _ in source_matches],
                                  'ratio_mediano': [numero(f['ratio_mediano']) for _, f in source_matches],
                                  'cv': [numero(f['cv']) for _, f in source_matches]})
            agreement = len(contrasts) == 1 and factor is not None and contrasts[0]['factor_catalogo'] == factor and contrasts[0]['ratio_mediano'] == [factor]
            status = 'factor_no_unico_o_invalido' if factor is None else 'coincide_catalogo_y_ratio_historico' if agreement else 'revisar_contraste' if contrasts else 'solo_presto'
            g = {'agrupacion_id': uid('G-', p['proyecto_id'], chapter, name), 'proyecto_id': p['proyecto_id'],
                 'capitulo': chapter, 'subcapitulo': name, 'tipo_agrupacion': 'tipologia_residencial' if residencial else 'agrupacion_presupuestaria',
                 'categoria_propuesta': kind if residencial else 'no_aplica',
                 'criterio_categoria': 'Etiqueta literal CASA/PAREO bajo Capitulo VIVIENDAS; no confirma clasificación oficial',
                 'factor_observado': factor, 'factores_distintos_fuente': sorted({str(v) if v is not None else '<NULO>' for _, v in rows}),
                 'n_viv_interno': factor if residencial and kind != 'pendiente' else None,
                 'estado_factor': status, 'cantidad_filas_recursos': len(rows),
                 'fuente_id': source_id, 'hoja': 'Recursos', 'columna_factor': 'N Viv. (Factor)',
                 'filas_excel': ranges(n for n, _ in rows), 'contrastes_historicos': contrasts}
            local.append(g)
        residential = [g for g in local if g['tipo_agrupacion'] == 'tipologia_residencial']
        total = sum(g['n_viv_interno'] for g in residential) if residential and all(g['n_viv_interno'] is not None for g in residential) else None
        project_results.append({**p, 'filas_recursos': sum(len(r) for r in entries.values()), 'agrupaciones': len(local),
                                'tipologias_residenciales': len(residential),
                                'tipologias_con_contraste_historico': sum(g['estado_factor'] == 'coincide_catalogo_y_ratio_historico' for g in residential),
                                'n_viv_interno_observado': total,
                                'alcance_conteo': 'Capitulo VIVIENDAS; una vez por tipología; no certifica cobertura contractual',
                                'pendientes': ([] if p['estado_clasificacion'] == 'confirmada' else ['Confirmar clasificación oficial con respaldo']) +
                                  (['Confirmar cobertura completa del proyecto'] if total is not None else ['Confirmar tipologías y conteo residencial; factor de edificio no equivale a departamentos']) +
                                  (['Completar contraste de tipologías sin enlace Batalla'] if any(g['estado_factor'] != 'coincide_catalogo_y_ratio_historico' for g in residential) else [])})
        groups.extend(local)

    old_by_name = {v['nombre_fuente']: v for v in definitions if v.get('sistema', 'presto') == 'presto'}
    variables = []
    for system in ('presto', 'batalla'):
        rel = f'data/processed/diccionario_{system}.csv'
        for rownum, r in enumerate(leer_csv(rel), 2):
            name = r['variable']
            prior = old_by_name.get(name) if system == 'presto' else None
            v = dict(prior) if prior else {
                'variable_id': uid(system + '-', name), 'nombre_fuente': name,
                'origen': 'derivada' if r.get('derivada_de') else 'real', 'tipo': r['tipo_dato'],
                'unidad': 'según Unidad de la fila' if name == 'Cantidad' else 'no aplica (texto o categoría)',
                'granularidad': 'recurso dentro de partida, tipología y proyecto',
                'definicion': r['descripcion'], 'fuente': rel,
                'regla': 'Conservar valores y encabezado de origen; no agregar sin validar unidad y granularidad.'}
            if name == 'Precio Unit. ($)':
                v['unidad'] = 'CLP por unidad del recurso'
            if system == 'presto' and name == 'N Viv. (Factor)':
                v['definicion'] = contract['regla_n_viv']
                v['regla'] = 'El factor también aparece en obras no residenciales: no equivale siempre a viviendas. Contar una sola vez por tipología residencial; no duplicar pareos. Las cantidades oficiales de viviendas de los edificios siguen pendientes.'
            if system == 'presto' and name == 'Importe ($)':
                v['origen'] = 'real'
                v['regla'] = 'Conservar importe de origen. Una discrepancia con Cantidad por Precio Unitario no demuestra su causa; no atribuirla automáticamente a merma o rendimiento.'
            v.update(sistema=system, fuente_diccionario_id=fuente(rel), fila_diccionario_csv=rownum,
                     definicion_historica=r['descripcion'], nota_historica_no_revalidada=r.get('nota', ''),
                     formula_historica=r.get('derivada_de', ''), referencias_historicas_no_verificadas=r.get('referencia_data_brief', ''))
            variables.append(v)
    return {'version': 2, 'regla_n_viv': contract['regla_n_viv'], 'proyectos': project_results,
            'agrupaciones': groups, 'variables': variables, 'fuentes': list(sources.values()),
            'alcance': 'Fuentes reales; contraste histórico, no recalculado desde Batalla. Sin simulación ni EDA.'}


def validar(data):
    projects = {p['proyecto_id'] for p in data['proyectos']}
    sources = {s['fuente_id'] for s in data['fuentes']}
    for records, key in [(data['proyectos'], 'proyecto_id'), (data['agrupaciones'], 'agrupacion_id'), (data['variables'], 'variable_id'), (data['fuentes'], 'fuente_id')]:
        if len({r[key] for r in records}) != len(records):
            raise ValueError(f'Clave repetida: {key}')
    for g in data['agrupaciones']:
        if g['proyecto_id'] not in projects or g['fuente_id'] not in sources:
            raise ValueError('Referencia huérfana')
        if g['tipo_agrupacion'] != 'tipologia_residencial' and g['n_viv_interno'] is not None:
            raise ValueError('Conteo de vivienda en agrupación no residencial')
        if sum(b-a+1 for a,b in g['filas_excel']) != g['cantidad_filas_recursos']:
            raise ValueError('Trazabilidad de filas incompleta')
    for p in data['proyectos']:
        local = [g for g in data['agrupaciones'] if g['proyecto_id'] == p['proyecto_id']]
        if sum(g['cantidad_filas_recursos'] for g in local) != p['filas_recursos']:
            raise ValueError('Cobertura de recursos incorrecta')
        if p['estado_clasificacion'] == 'pendiente' and p['clasificacion_oficial'] is not None:
            raise ValueError('Clasificación pendiente asignada')
        if p['estado_clasificacion'] not in ('pendiente', 'confirmada'):
            raise ValueError('Estado de clasificación inválido')
        if p['estado_clasificacion'] == 'confirmada' and (p['clasificacion_oficial'] not in ('DS19', 'DS49', 'DS01', 'Inmobiliaria') or not p['fuente_confirmacion']):
            raise ValueError('Clasificación confirmada sin respaldo o fuera de dominio')
        residential = [g for g in local if g['tipo_agrupacion'] == 'tipologia_residencial']
        total = sum(g['n_viv_interno'] for g in residential) if residential and all(g['n_viv_interno'] is not None for g in residential) else None
        if total != p['n_viv_interno_observado']:
            raise ValueError('Total residencial no reconcilia')
    return True


def informe(data):
    text = ['# Revisión del Maestro de Proyectos y Variables', '',
            'Integración de fuentes disponibles. Las cantidades siguientes usan el criterio interno: pareo completo = una unidad; departamento = una vivienda. Son conteos observados, no certificaciones de cobertura contractual.', '',
            '| Proyecto | Filas Presto | Tipologías residenciales | Con contraste histórico | N Viv. interno observado | Clasificación oficial |',
            '| --- | ---: | ---: | ---: | ---: | --- |']
    for p in data['proyectos']:
        total = p['n_viv_interno_observado'] if p['n_viv_interno_observado'] is not None else 'Pendiente'
        text.append(f"| {p['nombre']} | {p['filas_recursos']} | {p['tipologias_residenciales']} | {p['tipologias_con_contraste_historico']} | {total} | {p['clasificacion_oficial'] or 'Pendiente'} |")
    text += ['', '## Alcance y pendientes', '',
             '- Los edificios tienen factores presupuestarios; no se suman como departamentos ni se extrae el conteo del nombre del archivo.',
             '- Las coincidencias con Batalla usan el catálogo y los ratios históricos. No son una nueva validación de las hojas Batalla.',
             '- El enlace de nombres ignora tildes y mayúsculas (Rauquen/Rauquén), conservando los nombres originales y rechazando nombres de proyecto ambiguos.',
             '- Las notas y referencias bibliográficas heredadas del diccionario se conservan identificadas como no revalidadas.',
             '- Las nueve clasificaciones oficiales están confirmadas. Las cantidades oficiales de departamentos o viviendas de Hacienda IV y Don Sebastián siguen pendientes.',
             '- No editar el JSON generado: se reemplaza al reconstruir desde config/maestro/proyectos.json y las fuentes registradas.', '',
             '## Tipologías residenciales sin contraste histórico coincidente', '',
             '| Proyecto | Tipología | Factor observado | Estado |', '| --- | --- | ---: | --- |']
    names = {p['proyecto_id']: p['nombre'] for p in data['proyectos']}
    for g in data['agrupaciones']:
        if g['tipo_agrupacion'] == 'tipologia_residencial' and g['estado_factor'] != 'coincide_catalogo_y_ratio_historico':
            text.append(f"| {names[g['proyecto_id']]} | {g['subcapitulo']} | {g['factor_observado']} | {g['estado_factor']} |")
    text += ['', '## Trazabilidad', '', 'maestro.json contiene hashes SHA-256 de las fuentes, hoja y rangos exactos de filas Excel por agrupación. Las claves derivan del ID de proyecto y etiquetas fuente; un cambio de etiqueta requiere revisar su correspondencia.', '',
             f"Cobertura: {len(data['proyectos'])} proyectos, {len(data['agrupaciones'])} agrupaciones presupuestarias o residenciales y {len(data['variables'])} variables de Presto/Batalla.", '']
    return '\n'.join(text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument('--salida', type=Path, help='Raíz alternativa para verificar sin editar el proyecto')
    args = parser.parse_args()
    root = args.base.resolve()
    output = (args.salida or root).resolve()
    targets = [output / 'data/processed/maestro/maestro.json', output / 'reports/maestro/REVISION_MAESTRO.md']
    if any(p.resolve().is_relative_to((root / 'data/raw').resolve()) for p in targets):
        raise ValueError('No se permiten salidas dentro de raw')
    data = integrar(root)
    validar(data)
    for source in data['fuentes']:
        if sha(root / source['ruta']) != source['sha256']:
            raise ValueError('Una fuente cambió durante la integración')
    for target in targets:
        target.parent.mkdir(parents=True, exist_ok=True)
    targets[0].write_text(json.dumps(data, ensure_ascii=False, indent=2, allow_nan=False) + '\n', encoding='utf-8')
    targets[1].write_text(informe(data), encoding='utf-8')
    print(f"OK: {len(data['proyectos'])} proyectos; {len(data['agrupaciones'])} agrupaciones; {len(data['variables'])} variables.")


if __name__ == '__main__':
    main()
