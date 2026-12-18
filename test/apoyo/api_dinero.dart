import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Backend en memoria para el retiro en el local, el saldo, los retiros de
/// fondos y la cuenta de abono, con las reglas del contrato que usa M12.
class ApiDinero {
  final pedidos = <http.Request>[];

  /// Null: la ruta del saldo no existe (como en develop 03d8696).
  Map<String, dynamic>? saldo = {
    'enCustodia': 2990,
    'disponible': 7433,
    'enTransferencia': 0,
    'totalTransferido': 18750,
    'umbralRetiro': 5000,
    'retiroHabilitado': true,
    'cuentaAbono': cuentaFalsa(),
  };
  final retiros = <Map<String, dynamic>>[];
  bool pendientesDeRetiro = false;

  /// Resumen semanal (#43); null: la ruta responde 500.
  Map<String, dynamic>? resumen = resumenFalso();

  /// Movimientos (#45), del más reciente al más antiguo.
  final movimientos = <Map<String, dynamic>>[];

  /// Perfil del local (#10); su cuenta de abono es la del saldo.
  final perfil = perfilLocalFalso();
  final cambiosLocal = <Map<String, dynamic>>[];

  /// La próxima llamada falla sin conexión, después de llegar al servidor.
  bool cortarRespuesta = false;
  int restantes = 10, efectosEntrega = 0;
  final _respuestas = <String, http.Response>{};
  final _entregados = <String>{};

  http.Response _json(Object? cuerpo, [int estado = 200]) => http.Response(
    jsonEncode(cuerpo),
    estado,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _error(
    int estado,
    String codigo,
    String mensaje, [
    Map<String, String> detalles = const {},
  ]) => _json({
    'code': codigo,
    'message': mensaje,
    'details': [
      for (final MapEntry(:key, :value) in detalles.entries)
        {'campo': key, 'motivo': '', 'valor': value},
    ],
  }, estado);

  late final cliente = MockClient((r) async {
    pedidos.add(r);
    final respuesta = _responder(r);
    if (cortarRespuesta) {
      cortarRespuesta = false;
      throw http.ClientException('sin conexión');
    }
    return respuesta;
  });

  http.Response _responder(http.Request r) {
    final ruta = r.url.path.replaceFirst('/api/v1', '');
    final cuerpo = r.body.isEmpty ? null : jsonDecode(r.body);
    final clave = r.headers['X-Idempotency-Key'];

    if (ruta == '/comercios/me/validaciones-retiro') {
      if ((cuerpo as Map)['metodo'] == 'QR') {
        return cuerpo['qrToken'] == 'tok-qr-123'
            ? _json(verificacionFalsa('val-1'))
            : _error(404, 'CREDENCIAL_NO_ENCONTRADA', 'Credencial inválida.');
      }
      final codigo = cuerpo['codigoRespaldo'] as String;
      switch (codigo) {
        case '111111':
          return _json(verificacionFalsa('val-1'));
        case '222222':
          return _error(403, 'PEDIDO_DE_OTRO_COMERCIO', 'Otro comercio.');
        case '333333':
          return _error(409, 'CREDENCIAL_VENCIDA', 'La credencial ha vencido.');
        case '444444':
          return _error(409, 'PEDIDO_YA_RETIRADO', 'Ya retirado.', {
            'retiradoEn': '2026-12-04T19:31:12-03:00',
          });
        case '555555':
          return _error(422, 'VENTANA_NO_INICIADA', 'No comienza.', {
            'ventana.inicio': '2026-12-04T19:00:00-03:00',
          });
      }
      restantes--;
      return _error(404, 'CREDENCIAL_NO_ENCONTRADA', 'Credencial inválida.', {
        'intentosFallidosRestantes': '$restantes',
      });
    }
    final confirmar = RegExp(
      r'^/comercios/me/validaciones-retiro/([^/]+)/confirmar$',
    ).firstMatch(ruta);
    if (confirmar != null) {
      if (clave == null) return _error(400, 'VALIDACION_ESQUEMA', 'Sin clave.');
      final previa = _respuestas[clave];
      if (previa != null) return previa;
      final id = confirmar[1]!;
      if (!_entregados.add(id)) {
        return _error(409, 'PEDIDO_YA_RETIRADO', 'Ya retirado.', {
          'retiradoEn': '2026-12-04T19:31:12-03:00',
        });
      }
      efectosEntrega++;
      return _respuestas[clave] = _json({
        'pedidoId': 'pe1',
        'numeroPedido': 'P-20261204-0184',
        'estado': 'RETIRADA',
        'retiradoEn': '2026-12-04T19:31:12-03:00',
        'montoLiberado': 2990,
        'porcentajeLiberado': 100,
        'estadoFondos': 'DISPONIBLE',
        'saldoDisponible': 10423,
        'credencialInvalidada': true,
      });
    }

    if (ruta == '/comercios/me/finanzas/resumen-semanal') {
      return resumen == null
          ? _error(500, 'ERROR_INTERNO', 'Ocurrió un error inesperado.')
          : _json(resumen);
    }
    if (ruta == '/comercios/me/finanzas/movimientos') {
      final page = int.parse(r.url.queryParameters['page']!);
      final size = int.parse(r.url.queryParameters['size']!);
      final q = r.url.queryParameters;
      // Filtros de #45: tipo y días de la fecha, ambos incluidos.
      final elegidos = [
        for (final m in movimientos)
          if ((q['tipo'] == null || m['tipo'] == q['tipo']) &&
              (q['desde'] == null ||
                  (m['fecha'] as String)
                          .substring(0, 10)
                          .compareTo(q['desde']!) >=
                      0) &&
              (q['hasta'] == null ||
                  (m['fecha'] as String)
                          .substring(0, 10)
                          .compareTo(q['hasta']!) <=
                      0))
            m,
      ];
      return _json({
        'items': elegidos.skip(page * size).take(size).toList(),
        'meta': {
          'page': page,
          'size': size,
          'totalItems': elegidos.length,
          'totalPages': (elegidos.length + size - 1) ~/ size,
        },
      });
    }
    if (ruta == '/comercios/me' && r.method == 'GET') {
      return _json({...perfil, 'cuentaAbono': ?saldo?['cuentaAbono']});
    }
    if (ruta == '/comercios/me' && r.method == 'PATCH') {
      return _cambiarLocal(cuerpo as Map<String, dynamic>);
    }
    if (ruta == '/comercios/me/finanzas/saldo') {
      return saldo == null
          ? _error(404, 'RECURSO_NO_ENCONTRADO', 'No se encontró la ruta.')
          : _json(saldo);
    }
    const base = '/comercios/me/finanzas/retiros-fondos';
    if (ruta == base && r.method == 'GET') {
      final page = int.parse(r.url.queryParameters['page']!);
      final size = int.parse(r.url.queryParameters['size']!);
      return _json({
        'items': retiros.reversed.skip(page * size).take(size).toList(),
        'meta': {
          'page': page,
          'size': size,
          'totalItems': retiros.length,
          'totalPages': (retiros.length + size - 1) ~/ size,
        },
      });
    }
    if (ruta == base && r.method == 'POST') {
      if (clave == null) return _error(400, 'VALIDACION_ESQUEMA', 'Sin clave.');
      final previa = _respuestas[clave];
      if (previa != null) return previa;
      final s = saldo ?? {'disponible': 7433, 'cuentaAbono': cuentaFalsa()};
      if (retiros.any((x) => x['estado'] == 'EN_TRANSFERENCIA')) {
        return _error(
          409,
          'RETIRO_FONDOS_EN_CURSO',
          'Ya tienes un retiro de fondos en curso',
        );
      }
      if ((s['disponible'] as int) < 5000) {
        return _error(
          422,
          'SALDO_INSUFICIENTE',
          'Necesitas al menos \$5.000 disponibles para retirar fondos',
        );
      }
      if (s['cuentaAbono'] == null) {
        return _error(
          422,
          'SIN_CUENTA_ABONO',
          'Registra una cuenta de abono en Perfil del local',
        );
      }
      final retiro = retiroFalso(
        'rf${retiros.length + 1}',
        s['disponible'] as int,
      );
      retiros.add(retiro);
      if (saldo != null) {
        saldo!
          ..['enTransferencia'] = saldo!['disponible']
          ..['disponible'] = 0
          ..['retiroHabilitado'] = false;
      }
      return _respuestas[clave] = _json(retiro, 201);
    }
    final uno = RegExp('^$base/([^/]+)\$').firstMatch(ruta);
    if (uno != null) {
      for (final x in retiros) {
        if (x['retiroFondosId'] == uno[1]) return _json(x);
      }
      return _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.');
    }

    if (ruta == '/comercios/me/cuenta-abono' && r.method == 'PUT') {
      final c = cuerpo as Map<String, dynamic>;
      if (!RegExp(r'^\d{7,8}-[\dkK]$').hasMatch(c['rutTitular'] as String) ||
          !RegExp(r'^\d{6,20}$').hasMatch(c['numeroCuenta'] as String)) {
        return _error(400, 'VALIDACION_ESQUEMA', 'Datos inválidos.');
      }
      if (c['rutTitular'] == '11111111-1') {
        return _error(422, 'RUT_INVALIDO', 'El RUT del titular no es válido');
      }
      if (pendientesDeRetiro) {
        return _error(
          409,
          'CAMBIO_RESTRINGIDO',
          'No puedes cambiar la cuenta de abono mientras tengas pedidos '
              'pendientes de retiro',
        );
      }
      final numero = c['numeroCuenta'] as String;
      final enmascarada = {
        'titular': c['titular'],
        'banco': c['banco'],
        'tipoCuenta': c['tipoCuenta'],
        'numeroEnmascarado': '****${numero.substring(numero.length - 4)}',
      };
      saldo?['cuentaAbono'] = enmascarada;
      return _json(enmascarada);
    }
    return _error(404, 'RECURSO_NO_ENCONTRADO', 'No se encontró la ruta.');
  }

  http.Response _cambiarLocal(Map<String, dynamic> c) {
    cambiosLocal.add(c);
    if (c.isEmpty ||
        c.values.any((v) => v == null) ||
        (c['telefonoContacto'] != null &&
            !RegExp(r'^\+569\d{8}$').hasMatch(c['telefonoContacto']))) {
      return _error(400, 'VALIDACION_ESQUEMA', 'Datos inválidos.', {
        for (final k in c.keys) k: '',
      });
    }
    final restringidos = {
      for (final k in ['direccion', 'comuna', 'horaCierre'])
        if (c.containsKey(k) && c[k] != perfil[k]) k: '${c[k]}',
    };
    if (pendientesDeRetiro && restringidos.isNotEmpty) {
      return _error(
        409,
        'CAMBIO_RESTRINGIDO',
        'Hay operaciones pendientes que impiden estos cambios.',
        restringidos,
      );
    }
    if (c['direccion'] == 'Calle Falsa 123') {
      return _error(
        422,
        'DIRECCION_NO_ENCONTRADA',
        'No se pudo ubicar la dirección.',
        {'direccion': 'Calle Falsa 123'},
      );
    }
    final horario =
        (c['horarioHabitualRetiro'] ?? perfil['horarioHabitualRetiro']) as Map;
    final cierre = (c['horaCierre'] ?? perfil['horaCierre']) as String;
    if ((horario['fin'] as String).compareTo(cierre) > 0) {
      return _error(
        422,
        'HORARIO_POSTERIOR_AL_CIERRE',
        'El horario habitual debe terminar a más tardar al cierre.',
        {'horarioHabitualRetiro.fin': '${horario['fin']}'},
      );
    }
    perfil.addAll(c);
    return _json({...perfil, 'cuentaAbono': ?saldo?['cuentaAbono']});
  }

  int contar(String metodo, String ruta) => pedidos
      .where(
        (r) =>
            r.method == metodo &&
            r.url.path.replaceFirst('/api/v1', '') == ruta,
      )
      .length;
}

Map<String, dynamic> cuentaFalsa() => {
  'titular': 'Panadería Los Aromos SpA',
  'banco': 'Banco del Estado de Chile',
  'tipoCuenta': 'CORRIENTE',
  'numeroEnmascarado': '****4821',
};

Map<String, dynamic> verificacionFalsa(String id) => {
  'validacionId': id,
  'metodo': 'CODIGO_RESPALDO',
  'expiraEn': '2026-12-04T19:32:00-03:00',
  'pedido': {
    'pedidoId': 'pe1',
    'numeroPedido': 'P-20261204-0184',
    'vecinoNombre': 'Camila R.',
    'items': [
      {
        'itemId': 'i1',
        'bolsaId': 'b1',
        'publicacionId': 'o1',
        'categoria': 'PANADERIA_PASTELERIA',
        'nombre': 'Bolsa panadería del día',
        'precioRemate': 2990,
        'valorMinimoGarantizado': 9500,
        'estadoBolsa': 'ADJUDICADA',
      },
    ],
    'total': 2990,
    'ventana': {
      'inicio': '2026-12-04T19:00:00-03:00',
      'fin': '2026-12-04T20:15:00-03:00',
      'limiteRetiro': '2026-12-04T20:30:00-03:00',
      'corteCierre': '2026-12-04T21:00:00-03:00',
    },
  },
};

Map<String, dynamic> retiroFalso(
  String id,
  int monto, {
  String estado = 'EN_TRANSFERENCIA',
}) => {
  'retiroFondosId': id,
  'monto': monto,
  'estado': estado,
  'cuentaDestino': cuentaFalsa(),
  'solicitadoEn': '2026-12-04T21:10:00-03:00',
  if (estado == 'TRANSFERIDO') 'transferidoEn': '2026-12-04T21:12:30-03:00',
  'intentos': [
    {
      'intento': 1,
      'ejecutadoEn': '2026-12-04T21:10:01-03:00',
      'resultado': estado == 'FALLIDO_REVERTIDO' ? 'RECHAZADA' : 'ACEPTADA',
    },
  ],
};

Map<String, dynamic> perfilLocalFalso() => {
  'comercioId': 'c1',
  'rutComercial': '76543210-3',
  'nombreComercial': 'Panadería Los Aromos',
  'direccion': 'Av. Alemania 0845',
  'comuna': 'TEMUCO',
  'ubicacion': {'lat': -38.7359, 'lng': -72.5904},
  'telefonoContacto': '+56991234567',
  'horaCierre': '21:00',
  'horarioHabitualRetiro': {'inicio': '19:00', 'fin': '20:15'},
  'estado': 'ACTIVA',
};

/// Ejemplo de RF-12: retiro de $2.990 y No retiro de $3.490 → $5.433.
Map<String, dynamic> resumenFalso() => {
  'semanaInicio': '2026-11-30T00:00:00-03:00',
  'semanaFin': '2026-12-06T23:59:59-03:00',
  'ingresosBrutosLiberados': 5433,
  'retirosValidados': {'cantidad': 1, 'montoLiberado': 2990},
  'compensacionesNoRetiro': {
    'cantidad': 1,
    'montoPedidos': 3490,
    'montoLiberado': 2443,
  },
  'bolsasVendidas': 3,
  'bolsasRetiradas': 1,
  'bolsasNoRetiradas': 1,
  'retirosPendientesHoy': [
    {
      'pedidoId': 'pe1',
      'numeroPedido': 'P-20261204-0184',
      'vecinoNombre': 'Camila R.',
      'cantidadBolsas': 2,
      'total': 5980,
      'ventana': {
        'inicio': '2026-12-04T19:00:00-03:00',
        'fin': '2026-12-04T20:15:00-03:00',
        'limiteRetiro': '2026-12-04T20:30:00-03:00',
        'corteCierre': '2026-12-04T21:00:00-03:00',
      },
    },
  ],
};

Map<String, dynamic> movimientoFalso(
  int n, {
  String tipo = 'LIBERACION',
  int monto = 2990,
  String estado = 'DISPONIBLE',
  bool conPedido = true,
  String fecha = '2026-12-04T19:31:12-03:00',
}) => {
  'movimientoId': 'm$n',
  'fecha': fecha,
  'tipo': tipo,
  if (conPedido) 'numeroPedido': 'P-20261204-${n.toString().padLeft(4, '0')}',
  'monto': monto,
  'estadoFondos': estado,
};
