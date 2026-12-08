"""Contrato de datos de la primera versión del dashboard Shiny."""
import csv
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


class DashboardContract(unittest.TestCase):
    def test_archivos_de_aplicacion(self):
        expected = [
            "src/eda/dashboard_app.R",
            "src/eda/dashboard_cargar_datos.R",
            "src/eda/dashboard_filtros_globales.R",
            "src/eda/dashboard_componentes_metodologia.R",
            "src/eda/dashboard_mod_resumen.R",
            "src/eda/dashboard_mod_proyectos.R",
            "src/eda/dashboard_mod_compras_bodega.R",
            "src/eda/dashboard_mod_materiales.R",
            "src/eda/dashboard_mod_calidad.R",
            "src/eda/dashboard_mod_modelos.R",
            "src/eda/dashboard_mod_proyecto_final.R",
            "src/eda/construir_dashboard_unico.py",
            "docs/dashboard_styles.css",
            "docs/DASHBOARD_EJECUCION.md",
            "www/logo_independencia.png",
            "config/simulacion/bases_dashboard.csv",
            "config/simulacion/variables_dashboard.csv",
        ]
        self.assertTrue(all((ROOT / path).exists() for path in expected))

    def test_jerarquia_clasificacion_proyecto(self):
        rows = read_csv(ROOT / "data/processed/eda_detallado/resumen_proyecto_escenario.csv")
        base = [row for row in rows if row["escenario_id"] == "base"]
        counts = {name: len({r["proyecto_id"] for r in base if r["clasificacion_oficial"] == name})
                  for name in ["DS19", "DS49", "DS01", "Inmobiliaria"]}
        self.assertEqual(counts, {"DS19": 3, "DS49": 2, "DS01": 0, "Inmobiliaria": 4})

    def test_indicadores_y_columnas(self):
        config = json.loads((ROOT / "config/indicadores_dashboard.json").read_text(encoding="utf-8"))
        self.assertEqual(len(config["filtros_globales"]), 4)
        self.assertEqual(len(config["indicadores"]), 8)
        self.assertEqual(config["filtros_globales"][2]["depende_de"], "clasificacion_oficial")
        self.assertEqual(len(config["analisis_bivariados"]), 3)
        self.assertTrue(config["interpretaciones_graficos"]["obligatorias"])
        self.assertEqual(config["catalogo_bases_variables"]["bases"], 7)
        self.assertEqual(config["catalogo_bases_variables"]["filtros_en_cascada"], ["base_id", "variable_id"])
        self.assertEqual(
            config["interpretaciones_graficos"]["reactivas_a"],
            ["escenario_id", "clasificacion_oficial", "proyecto_id"],
        )
        self.assertEqual(
            config["explicacion_bases"]["campos_obligatorios"],
            ["una_fila_representa", "funcion_analisis", "como_se_obtuvo", "origen_respaldo", "archivo", "limitacion"],
        )
        rows = read_csv(ROOT / "data/processed/eda_detallado/resumen_proyecto_escenario.csv")
        required = {
            "escenario_id", "proyecto_id", "nombre", "clasificacion_oficial",
            "valor_presupuesto_referencia", "valor_compras",
            "valor_consumo_proxy_referencia", "lead_time_medio_dias",
            "recepciones", "salidas_bodega", "salidas_vinculadas_actividad_pct",
        }
        self.assertTrue(required.issubset(rows[0]))


    def test_fichas_metodologicas_y_bivariados(self):
        helper = (ROOT / "src/eda/dashboard_componentes_metodologia.R").read_text(encoding="utf-8")
        self.assertIn("Cómo se obtuvo", helper)
        self.assertIn("Origen y respaldo", helper)
        self.assertIn("Límite de interpretación", helper)
        expected_outputs = {
            "dashboard_mod_proyectos.R": "avance_consumo",
            "dashboard_mod_compras_bodega.R": "valor_lead",
            "dashboard_mod_materiales.R": "ratio_valor_compra_presupuesto",
        }
        for filename, marker in expected_outputs.items():
            source = (ROOT / "src/eda" / filename).read_text(encoding="utf-8")
            self.assertIn(marker, source)

    def test_graficos_finales_no_muestran_interpretaciones(self):
        source = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "comparacion_texto", "avance_texto", "bivariado_texto",
            "interpretacion_grafico_ui", "explicacion_grafico_ui",
            "Cada punto", "Qué se observa con los filtros actuales",
        ]:
            self.assertNotIn(marker, source)
        for marker in ["xlab=", "ylab=", "legend("]:
            self.assertIn(marker, source)

    def test_catalogo_documenta_columnas_reales(self):
        bases = read_csv(ROOT / "config/simulacion/bases_dashboard.csv")
        catalogo = read_csv(ROOT / "config/simulacion/variables_dashboard.csv")
        self.assertEqual(len(bases), 7)
        self.assertEqual(len(catalogo), 95)
        self.assertEqual({row["base_id"] for row in catalogo}, {row["base_id"] for row in bases})
        paths = {
            "maestro_presupuesto": ROOT / "data/simulated/maestro_presupuesto.csv",
            "programacion_obra": ROOT / "data/simulated/programacion_obra.csv",
            "avance_obra": ROOT / "data/simulated/base/avance_obra.csv",
            "ordenes_compra": ROOT / "data/simulated/base/ordenes_compra.csv",
            "recepciones": ROOT / "data/simulated/base/recepciones.csv",
            "movimientos_bodega": ROOT / "data/simulated/base/movimientos_bodega.csv",
            "consumo_analitico": ROOT / "data/simulated/base/consumo_analitico.csv",
        }
        for base_id, path in paths.items():
            actual = set(read_csv(path)[0])
            documented = {row["variable_id"] for row in catalogo if row["base_id"] == base_id}
            self.assertEqual(actual, documented)

    def test_diccionario_interactivo_en_calidad(self):
        source = (ROOT / "src/eda/dashboard_mod_calidad.R").read_text(encoding="utf-8")
        for marker_text in [
            'selectInput(ns("base_id")', 'selectInput(ns("variable_id")',
            'output$ficha_base <- renderUI', 'output$ficha_variable <- renderUI',
            'output$tabla_variables <- renderTable', 'output$descargar_catalogo <- downloadHandler',
        ]:
            self.assertIn(marker_text, source)

    def test_script_unico_no_incluye_bloques_de_interpretacion(self):
        source = (ROOT / "dashboard_unico.R").read_text(encoding="utf-8")
        for marker in [
            "interpretacion_grafico_ui", "explicacion_grafico_ui",
            "Qué muestra:", "Qué se observa con los filtros actuales:",
            "Qué significa para este EDA:", "Ver detalle técnico",
        ]:
            self.assertNotIn(marker, source)

    def test_terminologia_visible_y_modelos_alineados_con_databrief(self):
        sources = {
            name: (ROOT / "src/eda" / name).read_text(encoding="utf-8")
            for name in [
                "dashboard_mod_resumen.R", "dashboard_mod_proyectos.R",
                "dashboard_mod_compras_bodega.R", "dashboard_mod_materiales.R",
                "dashboard_mod_calidad.R", "dashboard_mod_modelos.R",
            ]
        }
        visible_modules = "\n".join(sources.values())
        self.assertNotIn("consumo proxy", visible_modules.lower())
        self.assertIn("Consumo estimado:", sources["dashboard_mod_resumen.R"])
        self.assertIn("no representa automáticamente pérdida", sources["dashboard_mod_resumen.R"])
        catalog_text = "\n".join(
            (ROOT / path).read_text(encoding="utf-8-sig")
            for path in [
                "config/simulacion/bases_dashboard.csv",
                "config/simulacion/variables_dashboard.csv",
                "config/indicadores_dashboard.json",
            ]
        )
        self.assertNotIn("consumo proxy", catalog_text.lower())
        modelos = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "Etapas del proyecto y metodologías estadísticas",
            "Comparación de cantidades relacionadas",
            "Regresión lineal múltiple + MRP inicial",
            "requerimientos brutos",
            "Resultados metodológicos con datos simulados",
        ]:
            self.assertIn(marker, modelos)

    def test_dashboard_final_cinco_pestanas(self):
        app = (ROOT / "src/eda/dashboard_app.R").read_text(encoding="utf-8")
        final = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "1 · Contexto y datos", "2 · EDA e indicadores",
            "3 · Etapas y métodos", "4 · Diagnóstico", "5 · Resultados",
        ]:
            self.assertIn(marker, app)
        for marker in [
            "friedman.test", "wilcox.test", 'method = "holm"',
            "lm(", "step(", 'direction = "forward"', 'direction = "backward"',
            'direction = "both"', "RMSE (prueba temporal)", "MRP inicial",
            "Resultados metodológicos con datos simulados",
        ]:
            self.assertIn(marker, final)
        self.assertIn('selected = "base"', (ROOT / "src/eda/dashboard_filtros_globales.R").read_text(encoding="utf-8"))

    def test_revision_editorial_aprobada(self):
        app = (ROOT / "src/eda/dashboard_app.R").read_text(encoding="utf-8")
        resumen = (ROOT / "src/eda/dashboard_mod_resumen.R").read_text(encoding="utf-8")
        proyectos = (ROOT / "src/eda/dashboard_mod_proyectos.R").read_text(encoding="utf-8")
        calidad = (ROOT / "src/eda/dashboard_mod_calidad.R").read_text(encoding="utf-8")
        modelos = (ROOT / "src/eda/dashboard_mod_modelos.R").read_text(encoding="utf-8")
        self.assertIn("De la orden de compra macro a la compra por avance de obra", app)
        self.assertIn("logo_independencia.png", app)
        self.assertIn("Martín Elizondo Norambuena", app)
        self.assertIn("Francisca Aravena Garrido", app)
        self.assertIn("sábana de materiales", resumen)
        self.assertIn("Lead time promedio (días)", resumen)
        self.assertIn("tabla_escenarios_ui", proyectos)
        self.assertNotIn('plotOutput(ns("plazos")', proyectos)
        self.assertNotIn("Informe final", calidad)
        self.assertNotIn("Descargar informe final", calidad)
        self.assertIn("Información disponible actualmente", modelos)
        self.assertIn("Información real todavía necesaria", modelos)
        for column in ["Variable requerida", "Qué representa", "Función en el análisis", "Nivel de observación", "Disponibilidad actual", "Fuente real esperada", "Acción pendiente"]:
            self.assertIn(column, modelos)

    def test_modelo_autorizado_es_lineal_y_no_mrp_completo(self):
        source = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        self.assertIn("lm(", source)
        for call in ["glm(", "arima(", "randomForest(", "xgboost("]:
            self.assertNotIn(call, source)
        self.assertIn("requerimientos brutos", source.lower())
        self.assertIn("no incluye", source.lower())

    def test_seleccion_respeta_eda_y_separacion_temporal(self):
        source = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "evaluar_predictoras_eda", "Pasa al proceso de selección",
            "70% entrenamiento, 15% validación y 15% prueba",
            "AIC_entrenamiento", "RMSE_validacion", "MAE_validacion",
            "No alcanzó el criterio exploratorio declarado",
        ]:
            self.assertIn(marker, source)
        self.assertNotIn("Temporal 80/20", source)

    def test_diccionarios_separados_y_simulacion_documentada(self):
        source = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "diccionario_real_dashboard", "Presto consolidado",
            "Sábana de materiales consolidada", "fichas_simulacion_dashboard",
            "Regla o distribución efectivamente utilizada", "Parámetros numéricos",
            "Valor de sensibilidad definido para construir y comparar los tres escenarios",
            "Valores utilizados para generar el escenario",
            "Zona 2 · Variables simuladas y derivadas",
        ]:
            self.assertIn(marker, source)
        for path in [
            ROOT / "data/interim/eda/presto_consolidado.csv",
            ROOT / "data/interim/eda/batalla_consolidado.csv",
        ]:
            with path.open(encoding="utf-8-sig", newline="") as handle:
                for column in csv.DictReader(handle).fieldnames:
                    self.assertIn(f'"{column}"', source)

    def test_eda_y_comparaciones_actualizadas(self):
        source = (ROOT / "src/eda/dashboard_mod_proyecto_final.R").read_text(encoding="utf-8")
        for marker in [
            "Avance programado y observado a través del tiempo",
            "Porcentaje respecto de la cantidad presupuestada (%)",
            "Mostrar solo materiales comparables",
            "catalogo_comparables",
            "catalogo <- x[!duplicated(claves)",
            "analysis-flow",
        ]:
            self.assertIn(marker, source)
        self.assertNotIn("selección de los ocho materiales", source)


if __name__ == "__main__":
    unittest.main()
