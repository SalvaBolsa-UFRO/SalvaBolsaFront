import '../../../services/cliente.dart';
import '../../../services/formato.dart';

const rutaValidar = '/comercio/validar';

/// Error del código escrito, o null si son 6 dígitos.
String? revisarCodigo(String texto) => RegExp(r'^\d{6}$').hasMatch(texto.trim())
    ? null
    : 'Escribe los 6 dígitos del código de respaldo.';

DateTime? _instante(ErrorApi e, String campo) =>
    DateTime.tryParse(e.detalles[campo] ?? '');

/// Mensaje de la SRS (RF-13, A2 a A7) para cada rechazo.
String mensajeValidacion(ErrorApi e) {
  switch (e.codigo) {
    case 'CREDENCIAL_NO_ENCONTRADA':
      final quedan = int.tryParse(
        e.detalles['intentosFallidosRestantes'] ?? '',
      );
      return 'Código inválido. Revisa los 6 dígitos con el vecino.'
          '${quedan == null ? '' : ' Te quedan $quedan intentos antes del bloqueo.'}';
    case 'CREDENCIAL_VENCIDA':
      return 'Credencial vencida; pide al vecino actualizarla con conexión.';
    case 'PEDIDO_DE_OTRO_COMERCIO':
      return 'Este pedido no corresponde a tu local.';
    case 'PEDIDO_YA_RETIRADO':
      final cuando = _instante(e, 'retiradoEn');
      return cuando == null
          ? 'Este pedido ya fue retirado.'
          : 'Este pedido ya fue retirado el ${diaMes(cuando)} a las ${hora(cuando)}.';
    case 'VENTANA_NO_INICIADA':
      final inicio = _instante(e, 'ventana.inicio');
      return inicio == null
          ? 'El retiro aún no comienza.'
          : 'El retiro comienza a las ${hora(inicio)}.';
    case 'FUERA_DE_PLAZO_RETIRO':
      return 'Fuera del plazo de retiro.';
    case 'VALIDACION_BLOQUEADA':
      final hasta = _instante(e, 'desbloqueoEn');
      return 'Hubo demasiados intentos fallidos y la validación está '
          'bloqueada por 15 minutos.'
          '${hasta == null ? '' : ' Podrás validar de nuevo a las ${hora(hasta)}.'}';
    case 'VALIDACION_EXPIRADA':
      return 'La verificación expiró; vuelve a ingresar el código.';
  }
  return e.mensaje;
}
