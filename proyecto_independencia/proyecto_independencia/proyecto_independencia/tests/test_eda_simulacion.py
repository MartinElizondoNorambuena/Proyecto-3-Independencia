"""Pruebas de los productos del EDA simulado; no ajustan modelos."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "validador_eda", ROOT / "src" / "eda" / "validar_eda_simulacion.py"
)
validador = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validador)


class EDASimulacion(unittest.TestCase):
    def test_productos_eda_validos(self):
        self.assertTrue(validador.validar(ROOT).startswith("OK:"))

    def test_eda_no_crea_modelos(self):
        folder = ROOT / "data" / "processed" / "eda_simulacion"
        names = {p.name.lower() for p in folder.rglob("*") if p.is_file()}
        self.assertFalse(any("modelo" in name or "predic" in name for name in names))


if __name__ == "__main__":
    unittest.main()
