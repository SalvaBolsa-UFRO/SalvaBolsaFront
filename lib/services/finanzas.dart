import '../models/finanzas.dart';
import 'cliente.dart';

/// Saldo, retiros de fondos y cuenta de abono del comercio.
extension Finanzas on Cliente {
  static const _retiros = '/comercios/me/finanzas/retiros-fondos';

  Future<Saldo> obtenerSaldo() async =>
      Saldo.fromJson(await pedir('/comercios/me/finanzas/saldo'));

  /// Semana (lunes a domingo) que contiene [fecha], "2026-12-04", y
  /// retiros pendientes de hoy (#43). Sin [fecha], la semana en curso.
  Future<ResumenSemanal> obtenerResumenSemanal({String? fecha}) async =>
      ResumenSemanal.fromJson(
        await pedir(
          Uri(
            path: '/comercios/me/finanzas/resumen-semanal',
            queryParameters: fecha == null ? null : {'fecha': fecha},
          ).toString(),
        ),
      );

  /// Movimientos del más reciente al más antiguo (#45), con filtros
  /// opcionales por [tipo] y por días [desde] y [hasta] ("2026-12-04",
  /// ambos incluidos).
  Future<PaginaMovimientos> listarMovimientos({
    int pagina = 0,
    int tamano = 20,
    String? tipo,
    String? desde,
    String? hasta,
  }) async => PaginaMovimientos.fromJson(
    await pedir(
      Uri(
        path: '/comercios/me/finanzas/movimientos',
        queryParameters: {
          'page': '$pagina',
          'size': '$tamano',
          'tipo': ?tipo,
          'desde': ?desde,
          'hasta': ?hasta,
        },
      ).toString(),
    ),
  );

  Future<PaginaRetirosFondos> listarRetirosFondos({
    int pagina = 0,
    int tamano = 20,
  }) async => PaginaRetirosFondos.fromJson(
    await pedir('$_retiros?page=$pagina&size=$tamano'),
  );

  /// Pide transferir el 100 % del saldo disponible. La [clave] se repite en
  /// los reintentos de la misma solicitud.
  Future<RetiroFondos> solicitarRetiroFondos(String clave) async =>
      RetiroFondos.fromJson(
        await pedir(
          _retiros,
          metodo: 'POST',
          cuerpo: {'confirmado': true},
          cabeceras: {'X-Idempotency-Key': clave},
        ),
      );

  Future<RetiroFondos> obtenerRetiroFondos(String id) async =>
      RetiroFondos.fromJson(
        await pedir('$_retiros/${Uri.encodeComponent(id)}'),
      );

  /// Registra o reemplaza la cuenta; responde con la cuenta enmascarada.
  Future<CuentaAbono> registrarCuentaAbono(DatosCuentaAbono datos) async =>
      CuentaAbono.fromJson(
        await pedir(
          '/comercios/me/cuenta-abono',
          metodo: 'PUT',
          cuerpo: datos.toJson(),
        ),
      );
}
