"""Pruebas del criterio interno de N Viv.; no leen ni escriben bases."""
import importlib.util
from pathlib import Path
import unittest
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('catalogo', ROOT / 'src/14_catalogo_final.py')
catalogo = importlib.util.module_from_spec(spec)
spec.loader.exec_module(catalogo)


def tabla(factores=(3, 4, 5, 90)):
    return pd.DataFrame({'categoria': ['vivienda_pareada', 'vivienda_unica', 'departamento', 'equipamiento'],
                         'tipologia_presto': ['PAREO A', 'CASA B', 'DEPTO C', 'SEDE'],
                         'factor_n_viv': factores})


class ConteoInterno(unittest.TestCase):
    def test_pareo_departamento_y_equipamiento(self):
        self.assertEqual(catalogo.resumir_viviendas(tabla()), 12)

    def test_factores_invalidos_dejan_pendiente(self):
        for valor in [None, float('nan'), float('inf'), -1, 2.5, 'sin dato']:
            with self.subTest(valor=valor):
                self.assertIsNone(catalogo.resumir_viviendas(tabla((valor, 4, 5, 90))))

    def test_cero_explicito_es_valido(self):
        self.assertEqual(catalogo.resumir_viviendas(tabla((0, 4, 5, None))), 9)

    def test_tipologia_repetida_no_se_suma(self):
        df = tabla()
        df = pd.concat([df, df.iloc[[0]]], ignore_index=True)
        self.assertIsNone(catalogo.resumir_viviendas(df))

    def test_sin_residenciales_no_significa_cero(self):
        self.assertIsNone(catalogo.resumir_viviendas(tabla().iloc[3:]))


if __name__ == '__main__':
    unittest.main()
