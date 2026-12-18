import 'cliente.dart';

/// Altas de cuenta, confirmación de correo y cambio de contraseña
/// (RF-01, RF-02 y RF-04). Ninguna usa la sesión.
extension Cuentas on Cliente {
  /// Crea una cuenta de vecino pendiente de confirmar el correo (registrarVecino).
  Future<void> registrarVecino(Map<String, Object?> datos) => pedir(
    '/auth/registro/vecino',
    metodo: 'POST',
    cuerpo: datos,
    autenticado: false,
  );

  /// Indica si el responsable debe verificar su correo para poder entrar.
  Future<bool> registrarComercio(Map<String, Object?> datos) async {
    final respuesta = await pedir(
      '/auth/registro/comercio',
      metodo: 'POST',
      cuerpo: datos,
      autenticado: false,
    );
    return respuesta['estado'] == 'PENDIENTE_VERIFICACION';
  }

  /// Confirma el correo con el código del enlace (confirmarVerificacionEmail).
  Future<void> confirmarCorreo(String token) => pedir(
    '/auth/verificacion-email/confirmar',
    metodo: 'POST',
    cuerpo: {'token': token},
    autenticado: false,
  );

  /// Pide otro enlace de confirmación (reenviarVerificacionEmail). Devuelve el mensaje genérico.
  Future<String> reenviarConfirmacion(String email) =>
      _generico('/auth/verificacion-email/reenviar', email);

  /// Pide el enlace para cambiar la contraseña
  /// (solicitarRecuperacionPassword). Devuelve el mensaje
  /// genérico, el mismo exista o no el correo.
  Future<String> recuperarPassword(String email) =>
      _generico('/auth/password/recuperacion', email);

  /// Cambia la contraseña con el código del enlace (restablecerPassword).
  Future<void> restablecerPassword(String token, String nueva) => pedir(
    '/auth/password/restablecer',
    metodo: 'POST',
    cuerpo: {'token': token, 'nuevaPassword': nueva},
    autenticado: false,
  );

  Future<String> _generico(String ruta, String email) async {
    final datos = await pedir(
      ruta,
      metodo: 'POST',
      cuerpo: {'email': email},
      autenticado: false,
    );
    return datos is Map && datos['mensaje'] is String
        ? datos['mensaje'] as String
        : 'Si el correo está registrado, recibirás un enlace en los próximos '
              'minutos.';
  }
}
