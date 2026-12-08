"""Pruebas de las bases sintéticas; no ajustan modelos."""
import importlib.util
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("validador_bases", ROOT / "src/simulacion/validar_bases.py")
validador = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validador)


class GeneradorSimulacion(unittest.TestCase):
    def test_integridad_bases(self):
        self.assertTrue(validador.validar(ROOT).startswith("OK:"))

    def test_tres_escenarios_y_origen_visible(self):
        manifest = json.loads((ROOT / "data/simulated/manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(set(manifest["escenarios"]), {"favorable", "base", "adverso"})
        self.assertIn("No describen", manifest["advertencia"])

    def test_no_hay_resultados_de_modelos(self):
        names = {p.name for p in (ROOT / "data/simulated").rglob("*") if p.is_file()}
        self.assertFalse(any("modelo" in name.lower() or "predic" in name.lower() for name in names))


if __name__ == "__main__":
    unittest.main()
