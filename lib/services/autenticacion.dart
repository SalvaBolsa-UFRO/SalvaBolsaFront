import 'dart:async';

import 'cliente.dart';
import 'plataforma.dart';
import 'sesion/almacen.dart';

/// Inicio y cierre de sesión (RF-03; #5 y #7).
extension Autenticacion on Cliente {
  /// Entra con correo y contraseña. Si falla, lanza [ErrorApi] con el
  /// mensaje del servidor (genérico ante credenciales inválidas).
  Future<void> iniciarSesion(String email, String password) async {
    final datos = await pedir(
      '/auth/login',
      metodo: 'POST',
      cuerpo: {'email': email, 'password': password},
      autenticado: false,
    );
    if (datos is! Map ||
        !sesion.entrar(
          datos['accessToken'] as String,
          renovacion: datos['refreshToken'] as String?,
        )) {
      throw errorInesperado;
    }
    // Las credenciales guardadas de otra persona no se muestran a esta.
    await _sinFallar(() => Plataforma.credenciales.paraUsuario(sesion.usuario));
  }

  /// Cierra la sesión en el servidor y en la pestaña. La pestaña se cierra
  /// aunque el servidor no responda, y las credenciales guardadas se borran
  /// aunque la sesión ya hubiera vencido.
  Future<void> cerrarSesion() async {
    try {
      if (sesion.token != null) {
        await pedir(
          '/auth/logout',
          metodo: 'POST',
        ).timeout(const Duration(seconds: 5));
      }
    } catch (_) {
      // Sin conexión o sesión ya vencida: se cierra igual en la pestaña.
    } finally {
      if (sesion.token != null) sesion.cerrar();
      // Que el acceso ya no esté en el teléfono al terminar de salir.
      await _sinFallar(accesoAlDia);
      // En un teléfono compartido no quedan credenciales de esta persona.
      await _sinFallar(Plataforma.credenciales.borrarTodo);
    }
  }
}

/// El almacén del teléfono puede fallar (llavero bloqueado): no impide entrar
/// ni salir.
Future<void> _sinFallar(Future<void> Function() operacion) async {
  try {
    await operacion();
  } catch (_) {}
}
