"""Pruebas sin credenciales, red ni acceso al repositorio de trabajo."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from firmar_android import firmar, verificar_certificado
from publicar_android import publicar, validar_orden
from version_android import git, validar_etiqueta, version_android


class VersionAndroidTest(unittest.TestCase):
    def test_codigo_segun_etiqueta(self):
        self.assertEqual(version_android("v1.2.3"), ("1.2.3", 1002003))
        self.assertEqual(version_android("v0.0.1")[1], 1)
        self.assertEqual(version_android("v2100.0.0")[1], 2100000000)
        self.assertLess(version_android("v1.999.999")[1], version_android("v2.0.0")[1])

    def test_rechaza_etiquetas_ambiguas_o_fuera_de_rango(self):
        for tag in ("v1.2", "1.2.3", "v1.00.1", "v0.0.0", "v2100.0.1",
                    "v1.2.3-rc.1", "v1.1000.0", "v1.0.1000", "v1.0.2\n", "v1.0.3+4"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                version_android(tag)

    def test_etiquetas_ligeras_y_anotadas_en_git_aislado(self):
        previo = Path.cwd()
        with tempfile.TemporaryDirectory() as temporal:
            try:
                os.chdir(temporal)
                git("init", "-q", "--initial-branch=main")
                git("config", "user.name", "Pruebas")
                git("config", "user.email", "pruebas@example.invalid")
                git("config", "commit.gpgsign", "false")
                git("config", "tag.gpgsign", "false")
                git("commit", "--allow-empty", "-m", "base")
                git("update-ref", "refs/remotes/origin/main", "HEAD")
                git("tag", "v1.0.0")
                git("tag", "-a", "v1.0.1", "-m", "anotada")
                for tag in ("v1.0.0", "v1.0.1"):
                    self.assertEqual(validar_etiqueta(tag)[2], git("rev-parse", f"refs/tags/{tag}"))
                git("commit", "--allow-empty", "-m", "pendiente")
                git("tag", "v1.1.0")
                with self.assertRaisesRegex(ValueError, "main"):
                    validar_etiqueta("v1.1.0")
                with self.assertRaisesRegex(ValueError, "commit"):
                    validar_etiqueta("v1.0.0")
            finally:
                os.chdir(previo)


class FirmaAndroidTest(unittest.TestCase):
    def test_firma_requerida(self):
        with patch.dict(os.environ, {"ANDROID_HOME": "/sdk"}, clear=True):
            with self.assertRaisesRegex(ValueError, "android-release"):
                firmar(Path("entrada.apk"), Path("salida.apk"), "v1.0.0")

    def test_exige_un_solo_certificado_y_la_huella_correcta(self):
        informe = "Signer #1 certificate SHA-256 digest: " + "ab" * 32
        verificar_certificado(informe, ":".join(["AB"] * 32))
        for texto in ("", informe + "\n" + informe, "CN=Android Debug\n" + informe):
            with self.assertRaises(ValueError):
                verificar_certificado(texto, "ab" * 32)
        with self.assertRaises(ValueError):
            verificar_certificado(informe, "ac" * 32)


class PublicacionAndroidTest(unittest.TestCase):
    def test_impide_repetir_o_retroceder_version(self):
        validar_orden("v1.2.4", ["v1.2.3", "interna"])
        for tag in ("v1.2.2", "v1.2.3"):
            with self.assertRaises(ValueError):
                validar_orden(tag, ["v1.2.3"])

    @patch("publicar_android.subprocess.run")
    @patch("publicar_android.subprocess.check_output")
    def test_no_publica_si_cambia_la_etiqueta(self, consultar, ejecutar):
        consultar.side_effect = ["", "b" * 40]
        with self.assertRaisesRegex(ValueError, "cambió"):
            publicar("equipo/front", "v1.0.0", "a" * 40)
        ejecutar.assert_not_called()

    @patch("publicar_android.subprocess.run")
    @patch("publicar_android.subprocess.check_output")
    def test_publica_apk_estable_con_notas(self, consultar, ejecutar):
        consultar.side_effect = ["v1.0.0\n", "a" * 40]
        publicar("equipo/front", "v1.0.1", "a" * 40)
        ejecutar.assert_called_once_with([
            "gh", "release", "create", "v1.0.1", "SalvaBolsa.apk", "--repo", "equipo/front",
            "--verify-tag", "--generate-notes", "--latest", "--title", "SalvaBolsa v1.0.1",
        ], check=True)


if __name__ == "__main__":
    unittest.main()
