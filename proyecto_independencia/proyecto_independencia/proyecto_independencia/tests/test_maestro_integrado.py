"""Pruebas del maestro integrado; no modifican las fuentes."""
import copy
import importlib.util
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('maestro', ROOT / 'src/maestro/construir_maestro.py')
maestro = importlib.util.module_from_spec(spec)
spec.loader.exec_module(maestro)


class MaestroIntegrado(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads((ROOT / 'data/processed/maestro/maestro.json').read_text(encoding='utf-8'))

    def test_clasificaciones_confirmadas_y_pendientes(self):
        expected = {'PRY-001': 'Inmobiliaria', 'PRY-002': 'DS19', 'PRY-003': 'DS19', 'PRY-004': 'DS19',
                    'PRY-005': 'DS49', 'PRY-006': 'DS49', 'PRY-007': 'Inmobiliaria',
                    'PRY-008': 'Inmobiliaria', 'PRY-009': 'Inmobiliaria'}
        self.assertEqual({p['proyecto_id']: p['clasificacion_oficial'] for p in self.data['proyectos']}, expected)
        for p in self.data['proyectos']:
            confirmed = p['clasificacion_oficial'] is not None
            self.assertEqual(p['estado_clasificacion'], 'confirmada' if confirmed else 'pendiente')
            self.assertEqual(bool(p['fuente_confirmacion']), confirmed)
            self.assertEqual('Confirmar clasificación oficial con respaldo' in p['pendientes'], not confirmed)

    def test_integridad(self):
        self.assertTrue(maestro.validar(self.data))

    def test_cobertura_de_la_entrega(self):
        self.assertEqual(len(self.data['proyectos']), 9)
        self.assertEqual(len(self.data['variables']), 22)
        self.assertEqual(sum(p['filas_recursos'] for p in self.data['proyectos']), 43158)
        self.assertEqual(sum(p['tipologias_residenciales'] for p in self.data['proyectos']), 33)

    def test_conteos_internos_sin_duplicar_pareos(self):
        expected = {'PRY-001': None, 'PRY-002': None, 'PRY-003': 149, 'PRY-004': 102,
                    'PRY-005': 103, 'PRY-006': 279, 'PRY-007': 15, 'PRY-008': 31, 'PRY-009': 38}
        self.assertEqual({p['proyecto_id']: p['n_viv_interno_observado'] for p in self.data['proyectos']}, expected)

    def test_factores_conflictivos_o_faltantes(self):
        for values in ([], [None], [1, None], [1, 2], [-1], [1.5], ['texto'], [float('inf')]):
            self.assertIsNone(maestro.factor_unico(values))
        self.assertEqual(maestro.factor_unico([43, 43, '43']), 43)
        self.assertEqual(maestro.factor_unico([0, 0]), 0)

    def test_clave_duplicada_se_rechaza(self):
        data = copy.deepcopy(self.data)
        data['agrupaciones'].append(data['agrupaciones'][0])
        with self.assertRaises(ValueError):
            maestro.validar(data)

    def test_referencia_huerfana_se_rechaza(self):
        data = copy.deepcopy(self.data)
        data['agrupaciones'][0]['proyecto_id'] = 'NO-EXISTE'
        with self.assertRaises(ValueError):
            maestro.validar(data)

    def test_clasificacion_sin_respaldo_se_rechaza(self):
        data = copy.deepcopy(self.data)
        data['proyectos'][0].update(estado_clasificacion='confirmada', clasificacion_oficial='DS01', fuente_confirmacion=None)
        with self.assertRaises(ValueError):
            maestro.validar(data)

    def test_conteo_presupuestario_no_es_vivienda(self):
        data = copy.deepcopy(self.data)
        data['agrupaciones'][0]['n_viv_interno'] = 1
        with self.assertRaises(ValueError):
            maestro.validar(data)

    def test_cruce_con_y_sin_tilde(self):
        self.assertEqual(maestro.nombre_clave('Viñedos de Rauquén'), maestro.nombre_clave('Viñedos de Rauquen'))
        p = next(p for p in self.data['proyectos'] if p['proyecto_id'] == 'PRY-008')
        self.assertEqual(p['tipologias_con_contraste_historico'], 2)


if __name__ == '__main__':
    unittest.main()
