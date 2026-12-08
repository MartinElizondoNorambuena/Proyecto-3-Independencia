"""Pruebas de estructura y decisiones críticas de la especificación."""
import importlib.util
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("validador", ROOT / "src/simulacion/validar_especificacion.py")
validador = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validador)


class EspecificacionSimulacion(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        config = ROOT / "config/simulacion"
        cls.bases = json.loads((config / "bases.json").read_text(encoding="utf-8"))["bases"]
        cls.variables = json.loads((config / "variables.json").read_text(encoding="utf-8"))["variables"]
        cls.reglas = json.loads((config / "reglas.json").read_text(encoding="utf-8"))["reglas"]
        cls.parametros = json.loads((config / "parametros.json").read_text(encoding="utf-8"))["parametros"]

    def test_validador(self):
        self.assertTrue(validador.validar(ROOT).startswith("OK:"))

    def test_no_hay_datos_simulados(self):
        permitidos = {
            "bases.json", "variables.json", "reglas.json", "parametros.json",
            "escenarios.json", "bases_dashboard.csv", "variables_dashboard.csv",
        }
        self.assertEqual({p.name for p in (ROOT / "config/simulacion").iterdir()}, permitidos)

    def test_prioriza_datos_empresa_y_no_inventa_valores(self):
        por_id = {p["parametro_id"]: p for p in self.parametros}
        self.assertEqual(por_id["PAR-001"]["categoria"], "dato_empresa")
        self.assertEqual(len(por_id["PAR-001"]["valor"]["proyectos_clasificados"]), 9)
        self.assertEqual(len(por_id["PAR-001"]["valor"]["proyectos_con_n_viv_interno_observado"]), 7)
        supuestos = [p for p in self.parametros if p["categoria"] == "supuesto_escenario"]
        self.assertTrue(supuestos)
        self.assertTrue(all(p["valor"] is not None for p in supuestos))
        self.assertTrue(all(p["estado"] == "definido_supuesto_simulacion" for p in supuestos))

    def test_todas_las_variables_pendientes_tienen_parametro(self):
        pendientes = {v["variable_id"] for v in self.variables if v["parametro_estado"].startswith("pendiente")}
        cubiertas = {v for p in self.parametros for v in p["variables_afectadas"]}
        self.assertTrue(pendientes.issubset(cubiertas))

    def test_gantt_y_avance_separados(self):
        ids = {b["base_id"] for b in self.bases}
        self.assertIn("programacion_obra", ids)
        self.assertIn("avance_obra", ids)

    def test_orden_recepcion_bodega_separadas(self):
        ids = {b["base_id"] for b in self.bases}
        self.assertTrue({"ordenes_compra", "recepciones", "movimientos_bodega"}.issubset(ids))

    def test_consumo_es_proxy(self):
        variables = {v["variable_id"]: v for v in self.variables}
        self.assertIn("proxy", variables["cantidad_observada_proxy_periodo"]["definicion"].lower())
        self.assertEqual(variables["costo_pedido"]["parametro_estado"], "fuera_alcance_inicial")

    def test_sin_parametros_ocultos(self):
        pendientes = [v for v in self.variables if v["parametro_estado"].startswith("pendiente")]
        self.assertGreaterEqual(len(pendientes), 10)

    def test_sin_modelos_ajustados(self):
        regla = next(r for r in self.reglas if r["regla_id"] == "R14")
        self.assertIn("no ajusta", regla["enunciado"])


if __name__ == "__main__":
    unittest.main()
