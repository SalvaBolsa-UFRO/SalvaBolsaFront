# SalvaBolsa — aplicación web y móvil

Aplicación Flutter de SalvaBolsa para web, Android e iOS: los vecinos descubren y rescatan bolsas sorpresa, y los comercios publican bolsas y validan retiros. Consume la API REST del repositorio backend SalvaBolsa (`/api/v1`).

**Android** · [Descargar SalvaBolsa.apk](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases/latest/download/SalvaBolsa.apk)
· [Ver versiones y novedades](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases)

La descarga directa estará disponible a partir de la primera versión publicada.

## Requisitos

- Flutter 3.50.1 (Dart 3.14), la versión fijada en `.fvmrc`.
- Git.
- Chrome para la web.
- Android Studio solo para Android.

Con una versión anterior, `flutter pub get` falla porque `pubspec.yaml` exige `sdk: ^3.14.0`.

## Instalación

Con fvm, ejecuta estos comandos desde la carpeta del proyecto. `fvm install` lee la versión fijada en `.fvmrc`:

```powershell
dart pub global activate fvm
fvm install
fvm flutter pub get
```

Sin fvm, comprueba que `flutter --version` muestre Flutter 3.50.1 antes de ejecutar `flutter pub get`:

```powershell
flutter --version
flutter pub get
```

## Ejecutar contra el backend

La URL de la API se define al compilar con `--dart-define=API_URL=...`. Por defecto es `http://127.0.0.1:8000/api/v1`, según la constante `direccionApi` en `lib/services/cliente.dart`.

La web debe correr en `http://localhost:5173`, con el puerto fijado en `web_dev_config.yaml`, porque el backend solo acepta ese origen en CORS (`SALVABOLSA_WEB_ORIGINS`).

Para usar la API local:

```powershell
flutter run -d web-server --web-port=5173 --web-hostname=localhost
```

Para usar otro servidor, reemplaza `<servidor>` por su dominio:

```powershell
flutter run -d web-server --web-port=5173 --web-hostname=localhost --dart-define=API_URL=https://<servidor>/api/v1
```

Para Android, ver [docs/movil.md](docs/movil.md).

El backend se levanta según el README del repositorio SalvaBolsa (rama `develop`).

## Pruebas

Desde la carpeta del proyecto, ejecuta el análisis y las pruebas:

```powershell
flutter analyze
flutter test
```

Las pruebas de `test/` no necesitan levantar el backend: usan respuestas simuladas, incluida la API falsa de `test/apoyo/api_falsa.dart`.

Para correr un solo archivo:

```powershell
flutter test test/login_test.dart
```

## Estructura

- `lib/app/`: aplicación principal, rutas, tema e historial de navegación móvil.
- `lib/models/`: modelos de datos de bolsas, comercios, vecinos, compras, pedidos, finanzas y retiros.
- `lib/plataforma/`: integración móvil con almacenamiento seguro, GPS, escáner QR y apertura de la pasarela de pago.
- `lib/screens/publico/`: pantallas de inicio, ayuda, ingreso, registro, verificación de correo y recuperación de contraseña.
- `lib/screens/vecino/`: pantallas y reglas para descubrir bolsas, comprar, revisar rescates y editar el perfil.
- `lib/screens/comercio/`: pantallas y reglas para gestionar productos y bolsas, configurar el local y la cuenta de abono, consultar resumen y saldo, y validar retiros.
- `lib/services/`: cliente de la API, autenticación, operaciones del negocio y manejo de sesión, ubicación, pagos y credenciales.
- `lib/widgets/`: componentes compartidos de navegación, formularios, iconos, paginación y presentación.
- `test/`: pruebas de reglas, servicios y pantallas, con APIs falsas y otros apoyos.
- `docs/`: guía para ejecutar y compilar la aplicación en Android.
- `web/`: página de entrada, manifiesto e iconos de la aplicación web.
- `android/`: proyecto Android, configuración de Gradle, manifiestos y recursos nativos.
- `ios/`: proyecto de Xcode, configuración de Flutter, código de inicio, recursos y pruebas nativas de iOS.

## Ramas

El trabajo se integra en `develop`. La publicación de la web se hace desde `main`.

Cuando pasan las pruebas de un `push` a `main`, GitHub Actions también genera
un [APK de Android para pruebas](docs/movil.md#descargar-el-apk-desde-github)
que se puede descargar durante 14 días.

Una etiqueta estable como `v1.2.3` sobre un commit integrado en `main` publica
el APK firmado en GitHub Releases con notas automáticas. Antes de etiquetar,
configura la [firma y el entorno de publicación](docs/releases-android.md).

## Despliegue en la VPS

Tras un `push` a `main`, GitHub Actions analiza y prueba la aplicación, construye
la web Flutter con Nginx y la envía por SSH. Solo se actualiza el servicio `web`.
Los pull requests y las demás ramas ejecutan las comprobaciones sin publicar.

Antes de la primera publicación, sigue la guía `deploy/README.md` del repositorio
**SalvaBolsa** para instalar el receptor y configurar el entorno `vps`. Usa la
clave de despliegue de `frontend` y define la variable `API_URL` con la URL pública
completa, por ejemplo `https://salvabolsa.example/api/v1`. Un cambio de URL requiere
volver a ejecutar el despliegue del último commit de `main`.

## Docker

Para construir la imagen:

```powershell
docker build --build-arg API_URL=http://localhost:8000/api/v1 -t salvabolsa-front .
```

La primera vez descarga Flutter 3.50.1 desde el tag oficial; tarda varios minutos.

Para ejecutar y abrir http://localhost:8080:

```powershell
docker run -p 8080:80 salvabolsa-front
```

Para cambiar la API sin recompilar, crea un archivo `config.json` con `{"apiUrl": "https://api.ejemplo.cl/api/v1"}` en la carpeta actual y móntalo en `/usr/share/nginx/html/config.json`:

```powershell
docker run -p 8080:80 -v "${PWD}/config.json:/usr/share/nginx/html/config.json:ro" salvabolsa-front
```

Si `apiUrl` está vacío, como en `web/config.json`, se usa el valor de `--dart-define=API_URL`. El backend debe aceptar el origen `http://localhost:8080` en CORS (`SALVABOLSA_WEB_ORIGINS`).

## Prueba de integración

`integration_test/flujo_vecino_test.dart` entra con una cuenta de vecino real y comprueba que llega a Descubrir. Se salta si no se entregan `E2E_EMAIL` y `E2E_PASSWORD` o si el backend no responde.

En web se corre con `flutter drive` y necesita ChromeDriver en ejecución, además de un archivo `test_driver/integration_test.dart` estándar de `integration_test`. Reemplaza los puntos suspensivos por las credenciales de la cuenta:

```powershell
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/flujo_vecino_test.dart -d chrome --dart-define=E2E_EMAIL=... --dart-define=E2E_PASSWORD=...
```
