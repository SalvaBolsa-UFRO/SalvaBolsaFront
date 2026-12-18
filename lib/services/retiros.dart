import '../models/retiro.dart';
import 'cliente.dart';

/// Validación del retiro en el local (RF-13).
extension Retiros on Cliente {
  static const _ruta = '/comercios/me/validaciones-retiro';

  /// Verifica el código de respaldo de 6 dígitos. No libera fondos.
  Future<VerificacionRetiro> verificarCodigoRespaldo(String codigo) async =>
      VerificacionRetiro.fromJson(
        await pedir(
          _ruta,
          metodo: 'POST',
          cuerpo: {'metodo': 'CODIGO_RESPALDO', 'codigoRespaldo': codigo},
        ),
      );

  /// Verifica el QR escaneado de la credencial. No libera fondos.
  Future<VerificacionRetiro> verificarQr(String qrToken) async =>
      VerificacionRetiro.fromJson(
        await pedir(
          _ruta,
          metodo: 'POST',
          cuerpo: {'metodo': 'QR', 'qrToken': qrToken},
        ),
      );

  /// Confirma la entrega. La [clave] se repite en los reintentos de la
  /// misma confirmación, para no liberar los fondos dos veces.
  Future<EntregaConfirmada> confirmarEntrega(
    String validacionId,
    String clave,
  ) async => EntregaConfirmada.fromJson(
    await pedir(
      '$_ruta/${Uri.encodeComponent(validacionId)}/confirmar',
      metodo: 'POST',
      cabeceras: {'X-Idempotency-Key': clave},
    ),
  );
}
