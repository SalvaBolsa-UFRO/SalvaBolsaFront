"""Validar la versión y el origen de la etiqueta antes de compilar el APK."""
import re
import subprocess
import sys


def version_android(tag):
    if not re.fullmatch(r"v(?:0|[1-9][0-9]{0,3})(?:\.(?:0|[1-9][0-9]{0,2})){2}", tag):
        raise ValueError("Usa una etiqueta estable vX.Y.Z, sin ceros iniciales.")
    nombre = tag[1:]
    mayor, menor, parche = map(int, nombre.split("."))
    codigo = mayor * 1_000_000 + menor * 1_000 + parche
    if not 1 <= codigo <= 2_100_000_000:
        raise ValueError("La versión está fuera del intervalo de versionCode de Android.")
    return nombre, codigo


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def validar_etiqueta(tag):
    nombre, codigo = version_android(tag)
    ref = f"refs/tags/{tag}"
    if git("rev-parse", f"{ref}^{{commit}}") != git("rev-parse", "HEAD"):
        raise ValueError("La etiqueta no corresponde al commit de esta ejecución.")
    if subprocess.run(["git", "merge-base", "--is-ancestor", "HEAD", "refs/remotes/origin/main"]).returncode:
        raise ValueError("Solo se publican versiones de commits integrados en main.")
    # Para etiquetas anotadas se conserva el SHA del objeto tag, además de validar su commit.
    return nombre, codigo, git("rev-parse", ref)


if __name__ == "__main__":
    try:
        nombre, codigo, objeto = validar_etiqueta(sys.argv[1])
    except ValueError as exc:
        sys.exit(str(exc))
    print(f"nombre={nombre}")
    print(f"codigo={codigo}")
    print(f"objeto={objeto}")
