import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/pasarela/memoria.dart' as pasarela;
import '../services/plataforma.dart';
import '../services/sesion/memoria.dart' as sesion;
import '../services/ubicacion/memoria.dart' as ubicacion;
import 'credenciales_seguras.dart';
import 'escaner.dart';
import 'ubicacion_gps.dart';

/// Almacén cifrado del teléfono (Keystore en Android, Keychain en iOS).
const almacenSeguro = FlutterSecureStorage();
const _claveSesion = 'salvabolsa.sesion';

/// Prepara la aplicación para Android e iOS antes de `runApp`: reemplaza
/// las piezas que en la web resuelve el navegador.
Future<void> configurarMovil() async {
  Plataforma.movil = true;

  // Sesión: sobrevive a cerrar la app; las reglas de inactividad no cambian.
  sesion.accesoGuardado = await leerSesionSinFallar(
    () => almacenSeguro.read(key: _claveSesion),
    () => almacenSeguro.delete(key: _claveSesion),
  );
  sesion.alGuardar = (valor) => valor == null
      ? almacenSeguro.delete(key: _claveSesion)
      : almacenSeguro.write(key: _claveSesion, value: valor);

  // Pago: la pasarela se abre en el navegador y vuelve por salvabolsa://app.
  pasarela.origen = () => 'salvabolsa://app';
  pasarela.abrirPasarela = (url) async {
    try {
      return await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      return false; // Sin navegador que pueda abrirla.
    }
  };

  // Credencial de retiro: se ve sin conexión mientras no venza (RNF-16).
  Plataforma.credenciales = CredencialesSeguras(almacenSeguro);

  // Validar retiro: el comercio lee el QR con la cámara (RF-13).
  Plataforma.escanearQr = abrirEscaner;

  ubicacion.responderUbicacion = posicionGps;
  ubicacion.responderPermiso = permisoGps;
}

/// Lee la sesión guardada sin impedir que la app abra: si el almacén cifrado
/// falla (p. ej. la clave del Keystore ya no sirve tras restaurar el
/// teléfono), se descarta lo guardado y se arranca sin sesión.
Future<String?> leerSesionSinFallar(
  Future<String?> Function() leer,
  Future<void> Function() borrar,
) async {
  try {
    return await leer();
  } catch (_) {
    try {
      await borrar();
    } catch (_) {}
    return null;
  }
}
