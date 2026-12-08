"""Pruebas de contrato para el EDA detallado."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "validador_eda_detallado", ROOT / "src" / "eda" / "validar_eda_detallado.py"
)
validador = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validador)


class EDADetallado(unittest.TestCase):
    def test_productos_detallados_validos(self):
        self.assertTrue(validador.validar(ROOT).startswith("OK:"))

    def test_no_produce_modelos(self):
        folder = ROOT / "data" / "processed" / "eda_detallado"
        names = {p.name.lower() for p in folder.rglob("*") if p.is_file()}
        self.assertFalse(any("modelo" in name or "predic" in name for name in names))


if __name__ == "__main__":
    unittest.main()
