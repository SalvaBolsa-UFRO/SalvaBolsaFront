"""Publicar el APK verificado sin mover etiquetas ni sobrescribir versiones."""
import os
import subprocess
import sys

from version_android import version_android


def validar_orden(tag, publicadas):
    _, codigo = version_android(tag)
    for anterior in publicadas:
        try:
            _, previa = version_android(anterior)
        except ValueError:
            continue  # Solo se comparan las etiquetas estables de Android.
        if codigo <= previa:
            raise ValueError(f"{tag} debe ser posterior a la versión publicada {anterior}.")


def publicar(repo, tag, objeto):
    version_android(tag)
    versiones = subprocess.check_output([
        "gh", "api", "--paginate", f"repos/{repo}/releases?per_page=100",
        "--jq", ".[] | select(.draft == false and .prerelease == false) | .tag_name",
    ], text=True)
    validar_orden(tag, versiones.splitlines())
    actual = subprocess.check_output([
        "gh", "api", f"repos/{repo}/git/ref/tags/{tag}", "--jq", ".object.sha",
    ], text=True).strip()
    if not objeto or actual != objeto:
        raise ValueError("La etiqueta cambió desde la validación. Se cancela la publicación.")
    subprocess.run([
        "gh", "release", "create", tag, "SalvaBolsa.apk", "--repo", repo,
        "--verify-tag", "--generate-notes", "--latest", "--title", f"SalvaBolsa {tag}",
    ], check=True)


if __name__ == "__main__":
    try:
        publicar(os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_REF_NAME"], os.environ["OBJETO_TAG"])
    except ValueError as exc:
        sys.exit(str(exc))
