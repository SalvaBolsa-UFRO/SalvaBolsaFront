"""Alinear, firmar y verificar un APK ya compilado, sin ejecutar Gradle."""
import base64
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from version_android import version_android


def verificar_certificado(informe, esperada):
    huella = esperada.strip().lower().replace(":", "")
    firmas = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([a-fA-F0-9]+)$", informe, re.M)
    if not re.fullmatch("[0-9a-f]{64}", huella) or [s.lower() for s in firmas] != [huella]:
        raise ValueError("La firma del APK no coincide con ANDROID_CERT_SHA256.")
    if "CN=Android Debug" in informe:
        raise ValueError("La firma de depuración no sirve para publicar.")


def firmar(origen, destino, tag):
    nombre, codigo = version_android(tag)
    herramientas = Path(os.environ["ANDROID_HOME"]) / "build-tools" / "36.0.0"
    firmador = ["java", "-jar", herramientas / "lib" / "apksigner.jar"]
    contenido = os.environ.pop("ANDROID_KEYSTORE_BASE64", "").strip()
    clave = os.environ.pop("ANDROID_KEYSTORE_PASSWORD", "")
    esperada = os.environ.get("ANDROID_CERT_SHA256")
    if not contenido or not clave or not esperada:
        raise ValueError("Falta la clave, su contraseña o la huella en android-release.")

    with tempfile.TemporaryDirectory(dir=destino.parent) as carpeta:
        temporal = Path(carpeta)
        almacen = temporal / "firma.p12"
        alineado = temporal / "alineado.apk"
        apk = temporal / "firmado.apk"
        almacen.write_bytes(base64.b64decode(contenido, validate=True))
        subprocess.run([herramientas / "zipalign", "-P", "16", "4", origen, alineado], check=True)
        subprocess.run([
            *firmador, "sign", "--ks", almacen, "--ks-key-alias", "salvabolsa",
            "--ks-pass", "env:ANDROID_KEYSTORE_PASSWORD", "--key-pass", "env:ANDROID_KEYSTORE_PASSWORD",
            "--out", apk, alineado,
        ], check=True, env={**os.environ, "ANDROID_KEYSTORE_PASSWORD": clave})
        informe = subprocess.check_output([*firmador, "verify", "--print-certs", apk], text=True)
        verificar_certificado(informe, esperada)
        datos = subprocess.check_output([herramientas / "aapt", "dump", "badging", apk],
                                        encoding="utf-8", errors="replace")
        paquete = f"package: name='cl.salvabolsa' versionCode='{codigo}' versionName='{nombre}'"
        if not datos.startswith(paquete) or "application-debuggable" in datos:
            raise ValueError("El paquete, la versión o el modo de compilación del APK no coincide.")
        apk.replace(destino)


if __name__ == "__main__":
    try:
        firmar(Path(sys.argv[1]), Path("SalvaBolsa.apk"), os.environ["GITHUB_REF_NAME"])
    except ValueError as exc:
        sys.exit(str(exc))
