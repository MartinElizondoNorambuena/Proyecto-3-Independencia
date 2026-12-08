"""Validación de arquitectura del maestro. No escribe archivos."""
import json
from pathlib import Path


def validar(root, config=None):
    config = config or root / 'config' / 'maestro'
    def leer(nombre):
        return json.loads((config / nombre).read_text(encoding='utf-8'))
    contrato = leer('contrato.json')
    proyectos = leer('proyectos.json')
    variables = leer('variables.json')
    errores = []
    for registros, clave, campos in [(proyectos, 'proyecto_id', contrato['campos_proyecto']), (variables, 'variable_id', contrato['campos_variable'])]:
        ids = set()
        for r in registros:
            ident = r.get(clave)
            if not ident or ident in ids:
                errores.append(f'ID vacío o duplicado: {ident}')
            ids.add(ident)
            for campo in campos:
                if campo not in r:
                    errores.append(f'{ident}: falta {campo}')
    for p in proyectos:
        ident = p.get('proyecto_id')
        estado = p.get('estado_clasificacion')
        oficial = p.get('clasificacion_oficial')
        if estado not in contrato['estados_clasificacion']:
            errores.append(f'{ident}: estado inválido')
        if estado == 'confirmada' and (oficial not in contrato['clasificaciones_oficiales'] or not p.get('fuente_confirmacion')):
            errores.append(f'{ident}: confirmación sin clasificación válida o respaldo')
        if estado == 'pendiente' and (oficial is not None or p.get('fuente_confirmacion') is not None):
            errores.append(f'{ident}: pendiente debe tener clasificación y respaldo nulos')
        if p.get('clasificacion_propuesta') not in [None] + contrato['clasificaciones_oficiales']:
            errores.append(f'{ident}: propuesta inválida')
        archivo = p.get('archivo_presto', '')
        ruta = (root / archivo).resolve()
        if not archivo or not ruta.is_relative_to((root / 'data/raw').resolve()) or not ruta.is_file():
            errores.append(f'{ident}: fuente ausente o fuera de data/raw')
    for v in variables:
        if v.get('origen') not in contrato['origenes_variables']:
            errores.append(f'{v.get("variable_id")}: origen inválido')
        for campo in contrato['campos_variable']:
            if not v.get(campo):
                errores.append(f'{v.get("variable_id")}: {campo} vacío')
    if errores:
        raise ValueError('\n'.join(errores))
    pendientes = sum(p['estado_clasificacion'] == 'pendiente' for p in proyectos)
    return f'OK: {len(proyectos)} proyectos, {len(variables)} variables; {pendientes} clasificaciones pendientes.'


if __name__ == '__main__':
    print(validar(Path(__file__).resolve().parents[2]))
