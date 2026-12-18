# Publicar SalvaBolsa para Android

[Última versión](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases/latest)
· [Descarga directa](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases/latest/download/SalvaBolsa.apk)

| Evento en el frontend | Resultado después del análisis y las pruebas |
| --- | --- |
| Pull request a `develop` o `main`, o push a otra rama | Solo comprobaciones. |
| Push a `main` | Despliegue web y APK de prueba en Actions durante 14 días. |
| Creación de una etiqueta estable `vX.Y.Z` en un commit integrado en `main` | Firma permanente y GitHub Release con `SalvaBolsa.apk` y notas automáticas. La VPS queda intacta. |

## Preparar el entorno una vez

En **SalvaBolsaFront → Settings → Environments**, crea `android-release`.
En **Deployment branches and tags**, selecciona **Selected branches and tags**
y añade una regla de tipo **Tag** con el patrón `v*`. Conserva el entorno
`vps` para `main`. La distribución de Android no necesita las claves SSH.

En **Settings → Rules → Rulesets**, configura una regla activa para las etiquetas
`v*`. Restringe la creación a los responsables de publicar, protege las etiquetas
contra cambios y borrados y revisa quién puede omitir la regla. Los workflows se
ejecutan desde el código etiquetado. Revisa especialmente los cambios en
`.github/` antes de autorizar una etiqueta.

### Crear o recuperar la firma

Usa siempre el mismo almacén PKCS12, con alias `salvabolsa` y una única contraseña.
Si ya tienes la clave de distribución, reutilízala. Conserva una copia cifrada
fuera del repositorio y la contraseña en el gestor de contraseñas del equipo.
Perder la clave puede impedir las actualizaciones de las instalaciones existentes.

Para la primera versión, en PowerShell con Android Studio instalado, crea el almacén
en tu equipo. `keytool` pide la contraseña de forma interactiva. Usa una contraseña
larga y única. Los datos del certificado son públicos.

```powershell
$Keytool = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr\bin\keytool.exe'
$Directorio = Join-Path $HOME '.salvabolsa-android'
$Almacen = Join-Path $Directorio 'salvabolsa.p12'
New-Item -ItemType Directory -Path $Directorio -Force | Out-Null
if (Test-Path -LiteralPath $Almacen) { throw 'Ya existe un almacén. Conserva la clave original.' }
& $Keytool -genkeypair -storetype PKCS12 -keystore $Almacen -alias salvabolsa -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=SalvaBolsa'
```

Obtén la huella SHA-256 del **certificado público** en la misma terminal.

```powershell
$Certificado = Join-Path $Directorio 'salvabolsa.cer'
& $Keytool -exportcert -alias salvabolsa -keystore $Almacen -file $Certificado
if ($LASTEXITCODE -ne 0) { throw 'Falló la exportación del certificado' }
(Get-FileHash -Algorithm SHA256 -LiteralPath $Certificado).Hash
```

### Configurar GitHub

En el entorno `android-release` agrega estos cuatro valores.

| Tipo | Nombre | Contenido |
| --- | --- | --- |
| Environment secret | `ANDROID_KEYSTORE_BASE64` | Archivo `salvabolsa.p12` completo codificado en Base64 en una sola línea. |
| Environment secret | `ANDROID_KEYSTORE_PASSWORD` | Contraseña del almacén. |
| Environment variable | `ANDROID_CERT_SHA256` | Huella del certificado obtenida arriba, de 64 caracteres hexadecimales. |
| Environment variable | `API_URL` | La misma URL HTTPS que en `vps`, con el sufijo `/api/v1` y sin barra final. |

Para copiar el primer secreto sin imprimirlo, desactiva antes la sincronización
y el historial del portapapeles si están activos. Pega el resultado solo en el
campo del secreto y limpia el portapapeles después. Base64 es una codificación,
de modo que hay que proteger ese valor como la propia clave.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes($Almacen)) | Set-Clipboard
```

```powershell
Set-Clipboard -Value ' '
```

El job `publicar` utiliza el `GITHUB_TOKEN` automático con `contents: write`
para crear la release. La contraseña y la clave se entregan únicamente al paso
de firma. El certificado del APK firmado debe coincidir con `ANDROID_CERT_SHA256`.

## Etiquetar una versión

Integra el cambio por pull request desde `feature` a `develop` y luego de
`develop` a `main`. Espera a que termine la ejecución de `main` y comprueba
que la web y la API funcionan. En una copia limpia de SalvaBolsaFront usa
una versión nueva. Este ejemplo publica `v1.0.0` al ejecutar el último comando.

```powershell
git fetch origin main --tags
if ($LASTEXITCODE -ne 0) { throw 'Falló la actualización de main' }
git log -1 --oneline origin/main
git tag -a v1.0.0 origin/main -m "SalvaBolsa 1.0.0"
if ($LASTEXITCODE -ne 0) { throw 'Revisa si la etiqueta ya existe' }
git push origin refs/tags/v1.0.0
```

El workflow acepta tres números sin ceros iniciales, sin sufijos de prueba.
Usa `X.Y.Z` como `versionName` y calcula `versionCode = X × 1 000 000 + Y × 1 000 + Z`.
El componente menor y el parche admiten de 0 a 999. El resultado debe estar
entre 1 y 2 100 000 000. Por ejemplo, `v1.2.3` da `1.2.3` y `1002003`.
La siguiente publicación debe ser superior a las anteriores.

## Comprobar la publicación

1. En **Actions → Frontend** abre la ejecución de la etiqueta y comprueba
   **Firmar y publicar SalvaBolsa.apk**. El artefacto intermedio sin firma
   se conserva un día para transferirlo entre trabajos.
2. En **Releases** abre la versión y descarga `SalvaBolsa.apk` en **Assets**.
   El enlace permanente usa siempre el mismo nombre de archivo.
3. Comprueba la instalación sobre la versión estable anterior y la conexión
   con la API. Un APK de pruebas con una firma distinta puede requerir que
   se desinstale primero.

Si faltan secretos o la huella es incorrecta, corrige el entorno y vuelve a
ejecutar el workflow completo de la etiqueta original. Si GitHub dejó un borrador
tras un fallo de subida, revisa el borrador y sus adjuntos antes de reintentar.
Para corregir una versión ya publicada, prepara una etiqueta superior.
No muevas una etiqueta publicada ni cambies el certificado para resolver un error.

Para ejecutar las pruebas del proceso sin publicar nada, usa
`python -B -m unittest discover -s .github/scripts` desde la raíz del frontend.
