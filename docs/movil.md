# Aplicación en Android

La misma app Flutter de la web, con la capa de plataforma del teléfono en `lib/plataforma/`.

## Descargar el APK desde GitHub

Para instalar la versión estable usa [Descargar SalvaBolsa.apk](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases/latest/download/SalvaBolsa.apk).
En [Releases](https://github.com/SalvaBolsa-UFRO/SalvaBolsaFront/releases) puedes
consultar las novedades y elegir versiones anteriores. El enlace directo se activa
con la primera publicación. Para mantener la firma entre actualizaciones sigue la
[guía de publicación](releases-android.md).

Si tienes un APK de prueba con otra firma, Android puede pedir que lo desinstales
antes de instalar la versión estable. Esto elimina los datos locales de la app.

### APK temporal de main

Cada `push` a `main`, incluido un merge, genera un APK universal cuando pasan
el análisis y las pruebas. El trabajo **Generar APK de Android** se ejecuta
en paralelo al despliegue web. Si falla el envío por SSH, el APK se puede
descargar igualmente cuando su propio trabajo haya terminado con éxito.

1. En GitHub abre **SalvaBolsaFront → Actions → Frontend**.
2. Selecciona la ejecución de `main` correspondiente al cambio que quieres probar.
3. En **Summary → Artifacts**, [descarga el artefacto](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)
   `SalvaBolsa-<ejecución>-<intento>.apk`.
   Por ejemplo, `SalvaBolsa-42-1.apk` corresponde al primer intento de la
   ejecución 42. El artefacto se conserva 14 días.

GitHub entrega [el archivo APK directamente](https://github.com/actions/upload-artifact#usage).
El número de ejecución se usa como `versionCode`. El APK se compila en modo
`release` con la firma de prueba del proyecto. La clave puede cambiar entre
ejecutores de GitHub y Android puede rechazar una actualización sobre una
instalación anterior. Usa la versión de Releases para distribuir actualizaciones.

La compilación lee la variable `API_URL` del entorno `vps` del frontend, igual
que la web. Usa la URL HTTPS completa, por ejemplo `https://salvabolsa.example/api/v1`.
El teléfono debe poder acceder a esa dirección. El trabajo comprueba la firma
del APK antes de publicarlo. Si la URL falta o es inválida, el trabajo falla.

## Ejecutar en desarrollo

- Teléfono por USB (recomendado): con el backend encendido en el PC,
  `adb reverse tcp:8000 tcp:8000 && adb reverse tcp:8090 tcp:8090` y luego `flutter run`.
  El teléfono usa `127.0.0.1` como el PC, sin cambiar `API_URL`.
- Emulador: `flutter run --dart-define=API_URL=http://10.0.2.2:8000/api/v1`.
- Teléfono por wifi: `API_URL=http://<IP del PC>:8000/api/v1` y el backend escuchando en `0.0.0.0`.
- APK de prueba: `flutter build apk --debug` → `build/app/outputs/flutter-apk/app-debug.apk`
  (`adb install -r` para instalarlo). El http sin cifrar solo se permite en debug.

## Versión release

En release Android no permite http sin cifrar (`usesCleartextTraffic` solo está en el
manifiesto de debug), así que el backend local `http://127.0.0.1:8000` no responde.
La API debe ir por https y pasarse al compilar:

```
flutter build apk --release --dart-define=API_URL=https://<servidor>/api/v1
```

- Sin `--dart-define`, la app usa `http://127.0.0.1:8000/api/v1` y en release no conecta.
- La pasarela de pago también debe ser https.
- Por defecto la compilación local usa la firma de prueba. El workflow de etiquetas
  compila sin firma y ejecuta la firma permanente en un trabajo separado.
