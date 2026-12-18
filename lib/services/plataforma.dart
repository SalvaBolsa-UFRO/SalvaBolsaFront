import 'package:flutter/widgets.dart';

import 'credenciales_guardadas.dart';

/// Lo que cambia entre la web y el teléfono. La web y las pruebas usan los
/// valores por defecto; `configurarMovil()` los reemplaza al arrancar en
/// Android o iOS.
class Plataforma {
  Plataforma._();

  /// Verdadero solo en la aplicación instalada en el teléfono.
  static bool movil = false;

  /// Credenciales de retiro para mostrar sin conexión.
  static AlmacenCredenciales credenciales = CredencialesEnMemoria();

  /// Abre la cámara y devuelve el contenido del QR leído, o null si la
  /// persona cancela. Null en la web: ahí se escribe el código de respaldo.
  static Future<String?> Function(BuildContext context)? escanearQr;
}
