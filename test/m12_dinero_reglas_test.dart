import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/finanzas.dart';
import 'package:salvabolsa/screens/comercio/local/reglas_cuenta.dart';
import 'package:salvabolsa/screens/comercio/saldo/saldo.dart';
import 'package:salvabolsa/screens/comercio/validar/reglas_validar.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/formato.dart';
import 'package:salvabolsa/services/idempotencia.dart';

import 'apoyo/api_dinero.dart';

void main() {
  test('RUT: limpia puntos, acepta K y revisa el dígito', () {
    expect(leerRut('76.543.210-3'), '76543210-3');
    expect(leerRut(' 12345678-5 '), '12345678-5');
    expect(leerRut('10000013-k'), '10000013-K');
    expect(leerRut('76543210-4'), isNull);
    expect(leerRut('765432103'), isNull);
    expect(leerRut('123456-0'), isNull);
  });

  test('clave de idempotencia: UUID v4 distinto cada vez', () {
    final a = claveIdempotencia(), b = claveIdempotencia();
    final v4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(v4.hasMatch(a), isTrue);
    expect(a, isNot(b));
  });

  test('código de respaldo: exactamente 6 dígitos', () {
    expect(revisarCodigo('482913'), isNull);
    expect(revisarCodigo(' 482913 '), isNull);
    expect(revisarCodigo('48291'), isNotNull);
    expect(revisarCodigo('48291a'), isNotNull);
    expect(revisarCodigo(''), isNotNull);
  });

  test('mensajes de rechazo con los textos de la SRS (RF-13)', () {
    String m(String codigo, [Map<String, String> d = const {}]) =>
        mensajeValidacion(ErrorApi(409, codigo, 'del servidor', detalles: d));
    expect(
      m('CREDENCIAL_VENCIDA'),
      'Credencial vencida; pide al vecino actualizarla con conexión.',
    );
    expect(
      m('PEDIDO_DE_OTRO_COMERCIO'),
      'Este pedido no corresponde a tu local.',
    );
    expect(
      m('PEDIDO_YA_RETIRADO', {'retiradoEn': '2026-09-24T19:31:12-03:00'}),
      'Este pedido ya fue retirado el 24 sep a las 19:31.',
    );
    expect(
      m('VENTANA_NO_INICIADA', {'ventana.inicio': '2026-12-04T19:00:00-03:00'}),
      'El retiro comienza a las 19:00.',
    );
    expect(m('FUERA_DE_PLAZO_RETIRO'), 'Fuera del plazo de retiro.');
    expect(
      m('CREDENCIAL_NO_ENCONTRADA', {'intentosFallidosRestantes': '7'}),
      contains('Te quedan 7 intentos'),
    );
    expect(
      m('VALIDACION_BLOQUEADA', {'desbloqueoEn': '2026-12-04T19:55:00-03:00'}),
      contains('a las 19:55'),
    );
    expect(m('OTRO'), 'del servidor');
  });

  test('bancos: filtra sin tildes ni mayúsculas y exige uno de la lista', () {
    expect(filtrarBancos(''), hasLength(bancosChile.length));
    expect(filtrarBancos('ITAU'), ['Banco Itaú Chile']);
    expect(filtrarBancos('bancoestado'), ['Banco del Estado de Chile']);
    expect(filtrarBancos('bci'), ['Banco de Crédito e Inversiones']);
    expect(filtrarBancos('zzz'), isEmpty);
    final otro = validarCuenta(
      titular: 'Ana',
      rut: '76543210-3',
      banco: 'Mi banco',
      tipo: 'VISTA',
      numero: '123456',
    );
    expect(otro.errores, {'banco': 'Elige un banco de la lista.'});
  });

  test('cuenta de abono: errores por campo y datos limpios', () {
    final mal = validarCuenta(
      titular: '  ',
      rut: '76543210-4',
      banco: '',
      tipo: null,
      numero: '12a45',
    );
    expect(mal.datos, isNull);
    expect(mal.errores.keys, camposCuenta);
    final bien = validarCuenta(
      titular: ' Panadería SpA ',
      rut: '76.543.210-3',
      banco: 'Banco del Estado de Chile',
      tipo: 'VISTA',
      numero: '0001 2344 821',
    );
    expect(bien.datos!.toJson(), {
      'titular': 'Panadería SpA',
      'rutTitular': '76543210-3',
      'banco': 'Banco del Estado de Chile',
      'tipoCuenta': 'VISTA',
      'numeroCuenta': '00012344821',
    });
  });

  test('motivo para no retirar: umbral, cuenta y retiro en curso', () {
    Saldo s(int disponible, {bool cuenta = true, int curso = 0}) =>
        Saldo.fromJson({
          'enCustodia': 0,
          'disponible': disponible,
          'enTransferencia': curso,
          'totalTransferido': 0,
          'umbralRetiro': 5000,
          'retiroHabilitado': disponible >= 5000 && cuenta && curso == 0,
          if (cuenta) 'cuentaAbono': cuentaFalsa(),
        });
    expect(motivoSinRetiro(s(5000)), isNull);
    expect(motivoSinRetiro(s(4999)), contains('al menos \$5.000'));
    expect(
      motivoSinRetiro(s(9000, cuenta: false)),
      contains('Perfil del local'),
    );
    expect(motivoSinRetiro(s(0, curso: 7433)), contains('en curso'));
  });
}
