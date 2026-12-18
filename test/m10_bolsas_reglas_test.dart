import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/screens/comercio/bolsas/validacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/formato.dart';
import 'package:salvabolsa/services/publicaciones.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

// 12:07 del 4 de diciembre en Chile (UTC−3).
final ahora = DateTime.utc(2026, 12, 4, 15, 7);

FormularioPublicacion bueno() => FormularioPublicacion(
  plantillaId: 'p1',
  cantidad: '4',
  valorMinimo: '9.500',
  precio: '2990',
  inicio: '19:00',
  fin: '20:15',
);

void main() {
  test('horas de Chile para el servidor', () {
    expect(fechaChile(ahora), '2026-12-04');
    expect(instanteDeHoy('19:00', ahora), '2026-12-04T19:00:00-03:00');
    // En julio Chile está en UTC−4.
    expect(
      instanteDeHoy('08:30', DateTime.utc(2026, 7, 10, 15)),
      '2026-07-10T08:30:00-04:00',
    );
    expect(bueno().cuerpo(ahora), {
      'plantillaId': 'p1',
      'cantidad': 4,
      'valorMinimoGarantizado': 9500,
      'precioRemate': 2990,
      'ventanaInicio': '2026-12-04T19:00:00-03:00',
      'ventanaFin': '2026-12-04T20:15:00-03:00',
    });
  });

  test('el selector ofrece cuartos de hora hasta el cierre', () {
    final inicio = horasInicio(ahora, cierre: '21:00');
    expect(inicio.first, '12:00');
    expect(inicio.last, '20:45');
    final fin = horasFin(ahora, cierre: '21:10', inicio: '19:00');
    expect(fin.first, '19:15');
    expect(fin.last, '21:00'); // Horario laboral: hasta las 21:00.
    expect(horasFin(ahora).first, '12:15');
    expect(horasFin(ahora).last, '21:00');
    // Lo copiado se conserva aunque no calce.
    expect(horasFin(ahora, actual: '11:00').first, '11:00');
    expect(horasInicio(ahora, actual: '12:07'), contains('12:07'));
  });

  test('límite de retiro y cierre (RF-08)', () {
    expect(limiteRetiro('20:50', '21:00'), '21:00');
    expect(limiteRetiro('20:15', '21:00'), '20:30');
    expect(validarPublicacion(bueno(), ahora, cierre: '21:00'), isEmpty);
    expect(validarPublicacion(bueno()..fin = '21:15', ahora, cierre: '21:00'), {
      'fin': 'La ventana debe terminar antes del cierre (21:00).',
    });
    expect(validarPublicacion(bueno()..precio = '4800', ahora), {
      'precio': 'El descuento debe ser de al menos 50 %.',
    });
    expect(validarPublicacion(bueno()..precio = '4750', ahora), isEmpty);
  });

  test('errores del servidor junto a su campo', () {
    ErrorApi e(String c) => ErrorApi(422, c, 'x');
    expect(erroresDelServidor(e('VENTANA_POSTERIOR_AL_CIERRE')), {
      'fin': 'La ventana debe terminar antes del cierre del local.',
    });
    expect(
      erroresDelServidor(e('VENTANA_POSTERIOR_AL_CIERRE'), cierre: '21:00'),
      {'fin': 'La ventana debe terminar antes del cierre (21:00).'},
    );
    expect(erroresDelServidor(e('DESCUENTO_INSUFICIENTE'))!.keys, ['precio']);
    expect(erroresDelServidor(e('VENTANA_INVALIDA'))!.keys, ['fin']);
    expect(
      erroresDelServidor(const ErrorApi(409, 'TRANSICION_NO_PERMITIDA', 'x')),
      {'plantillaId': 'Este producto está archivado. Elige otro.'},
    );
    expect(erroresDelServidor(const ErrorApi(500, 'ERROR', 'x')), isNull);
  });

  test('clave de idempotencia UUID v4', () {
    final clave = claveNueva(Random(1));
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(clave),
      isTrue,
    );
    expect(claveNueva(), isNot(claveNueva()));
  });

  test('publicar envía la clave y la declaración', () async {
    late http.Request pedido;
    final cliente = Cliente(
      Sesion(),
      MockClient((r) async {
        pedido = r;
        return http.Response(jsonEncode(publicacionJson('n1')), 201);
      }),
      direccion: 'http://api',
    );
    final p = await cliente.publicarBolsas(bueno().cuerpo(ahora), clave: 'k1');
    expect(pedido.headers['X-Idempotency-Key'], 'k1');
    expect(jsonDecode(pedido.body)['declaracionSanitaria'], isTrue);
    expect(p.conteo.disponible, 4);
    expect(p.pedidos.single.vecinoNombre, 'Camila R.');
    expect(
      p.ventana.corteCierre.isAtSameMomentAs(DateTime.utc(2026, 12, 5)),
      isTrue,
    );
  });

  test('sin horario del local se sigue sin cierre', () async {
    final cliente = Cliente(
      Sesion(),
      MockClient((_) async => http.Response('{"code":"X"}', 404)),
      direccion: 'http://api',
    );
    expect(await cliente.obtenerHorarioLocal(), isNull);
  });
}

/// Publicación del contrato (PublicacionComercio).
Map<String, dynamic> publicacionJson(
  String id, {
  String nombre = 'Bolsa de pan',
  int disponible = 4,
  int reservada = 0,
  int despublicada = 0,
  bool ventaAbierta = true,
  List<Map<String, dynamic>>? pedidos,
}) => {
  'publicacionId': id,
  'plantilla': {
    'plantillaId': 'p1',
    'nombre': nombre,
    'categoria': 'PANADERIA_PASTELERIA',
  },
  'precioRemate': 2990,
  'valorMinimoGarantizado': 9500,
  'descuentoPorcentaje': 69,
  'ventana': {
    'inicio': '2026-12-04T19:00:00-03:00',
    'fin': '2026-12-04T20:15:00-03:00',
    'limiteRetiro': '2026-12-04T20:30:00-03:00',
    'corteCierre': '2026-12-04T21:00:00-03:00',
  },
  'conteo': {
    'total': disponible + reservada + despublicada,
    'disponible': disponible,
    'reservada': reservada,
    'retirada': 0,
    'expirada': 0,
    'despublicada': despublicada,
  },
  'ventaAbierta': ventaAbierta,
  'totalPotencial': (disponible + reservada + despublicada) * 2990,
  'pedidosConfirmados':
      pedidos ??
      [
        {
          'pedidoId': 'pe1',
          'numeroPedido': 'P-20261204-0001',
          'vecinoNombre': 'Camila R.',
          'cantidadBolsas': 1,
          'total': 2990,
          'estado': 'CONFIRMADA',
          'ventana': {
            'inicio': '2026-12-04T19:00:00-03:00',
            'fin': '2026-12-04T20:15:00-03:00',
            'limiteRetiro': '2026-12-04T20:30:00-03:00',
            'corteCierre': '2026-12-04T21:00:00-03:00',
          },
        },
      ],
  'creadaEn': '2026-12-04T12:01:00-03:00',
};
