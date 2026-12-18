import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/models/pedido.dart';
import 'package:salvabolsa/screens/vecino/rescates/reglas_rescates.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/formato.dart';
import 'package:salvabolsa/services/pedidos.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

import 'apoyo/api_falsa.dart';

const activos = GrupoPedidos.activos, historial = GrupoPedidos.historial;

void main() {
  group('formato de la Tabla 14', () {
    test('día y mes abreviado, en hora de Chile', () {
      expect(diaMes(DateTime.utc(2026, 9, 24, 15)), '24 sep');
      // 01:00 UTC del 1 de octubre todavía es 30 de septiembre en Chile.
      expect(diaMes(DateTime.utc(2026, 10, 1, 1)), '30 sep');
    });
    test('hora de 24 horas', () {
      expect(hora(DateTime.utc(2026, 9, 24, 23, 5)), '20:05');
      expect(hora(DateTime.utc(2026, 7, 1, 4)), '00:00');
    });
    test('ventana con guion largo', () {
      final inicio = DateTime.parse('2026-09-24T19:00:00-03:00');
      expect(
        ventanaRetiro(inicio, DateTime.parse('2026-09-24T20:15:00-03:00')),
        '24 sep, 19:00–20:15',
      );
      expect(
        ventanaRetiro(inicio, DateTime.parse('2026-09-25T00:30:00-03:00')),
        '24 sep, 19:00–25 sep, 00:30',
      );
    });
  });

  group('filtros en la dirección', () {
    final casos = <(Map<String, List<String>>, Filtros)>[
      ({}, const Filtros(activos)),
      (
        {
          'ver': ['historial'],
          'estado': ['ANULADA'],
          'pagina': ['3'],
        },
        const Filtros(historial, estado: 'ANULADA', pagina: 3),
      ),
      (
        {
          'ver': ['otro'],
          'estado': ['ANULADA'],
        },
        const Filtros(activos),
      ),
      (
        {
          'ver': ['historial'],
          'estado': ['toString'],
        },
        const Filtros(historial),
      ),
      // Repetido en la dirección: se ignora.
      (
        {
          'ver': ['historial', 'historial'],
          'estado': ['ANULADA', 'ANULADA'],
        },
        const Filtros(activos),
      ),
      // Un estado activo no es un filtro del historial.
      (
        {
          'ver': ['historial'],
          'estado': ['RESERVADA'],
        },
        const Filtros(historial),
      ),
    ];
    for (final (direccion, esperado) in casos) {
      test('lee $direccion', () => expect(leerFiltros(direccion), esperado));
    }
    for (final pagina in ['0', '-1', '1.5', 'abc', '', '99999999999']) {
      test('una página "$pagina" abre la primera', () {
        expect(
          leerFiltros({
            'pagina': [pagina],
          }).pagina,
          1,
        );
      });
    }
    test('escribe solo los filtros necesarios', () {
      expect(escribirFiltros(const Filtros(activos)), isEmpty);
      expect(
        escribirFiltros(
          const Filtros(historial, estado: 'RETIRADA', pagina: 2),
        ),
        {'ver': 'historial', 'estado': 'RETIRADA', 'pagina': '2'},
      );
      expect(direccionRescates(const Filtros(activos)), rutaRescates);
      expect(
        direccionRescates(const Filtros(historial, pagina: 2)),
        '/vecino/rescates?ver=historial&pagina=2',
      );
    });
  });

  group('reglas de la tarjeta', () {
    final casos = {
      600000: '10:00',
      545000: '09:05',
      200: '00:01',
      0: '00:00',
      -5000: '00:00',
    };
    casos.forEach((ms, esperado) {
      test('muestra $ms ms como $esperado', () {
        expect(tiempoRestante(Duration(milliseconds: ms)), esperado);
      });
    });
    test('explica el total según el estado', () {
      expect(textoTotal('RESERVADA'), 'Por pagar');
      expect(textoTotal('ANULADA'), 'Sin cobro');
      expect(textoTotal('EXPIRADA_NO_SHOW'), 'Pagado');
    });
    test('explica los reembolsos', () {
      expect(tituloReembolso('NO_RETIRO_30'), 'Reembolso (30 %)');
      expect(tituloReembolso('PAGO_TARDIO_100'), 'Reembolso (100 %)');
      expect(tituloReembolso('COBRO_DUPLICADO_100'), 'Reembolso (100 %)');
      expect(estadoReembolso('SOLICITADO', null), 'Devolución en proceso');
      expect(estadoReembolso('REINTENTANDO', null), 'Devolución en proceso');
      expect(estadoReembolso('FALLIDO', null), 'No se pudo devolver');
      expect(estadoReembolso('COMPLETADO', null), 'Devuelto');
      // Fecha de Chile: 02:00 UTC del 1 de octubre es 30 de septiembre.
      expect(
        estadoReembolso('COMPLETADO', DateTime.utc(2026, 10, 1, 2)),
        'Devuelto el 30 sep',
      );
    });
    test('textos del estado vacío', () {
      expect(
        textoVacio(const Filtros(activos), 0),
        'No tienes pedidos activos',
      );
      expect(
        textoVacio(const Filtros(historial), 0),
        'Tu historial está vacío',
      );
      expect(
        textoVacio(const Filtros(historial, estado: 'ANULADA'), 0),
        'No tienes pedidos con este estado',
      );
      expect(
        textoVacio(const Filtros(historial, pagina: 9), 3),
        'No hay pedidos en esta página',
      );
    });
  });

  group('llamada al backend', () {
    Future<Uri> pedirCon(Future<void> Function(Cliente) llamar) async {
      late Uri url;
      final sesion = Sesion();
      final cliente = Cliente(
        sesion,
        MockClient((r) async {
          url = r.url;
          return http.Response(
            '{"items":[],"meta":{"page":0,"size":10,"totalItems":0,'
            '"totalPages":0}}',
            200,
          );
        }),
        direccion: 'http://api',
      );
      await llamar(cliente);
      sesion.dispose();
      return url;
    }

    test('pide los activos con los filtros correctos', () async {
      final url = await pedirCon((c) => c.listarPedidos(activos, 1));
      expect(
        url.toString(),
        'http://api/vecinos/me/pedidos?grupo=ACTIVOS&page=0&size=10',
      );
    });
    test('pide el historial con estado y página', () async {
      final url = await pedirCon(
        (c) => c.listarPedidos(historial, 3, estado: 'RETIRADA'),
      );
      expect(
        url.toString(),
        'http://api/vecinos/me/pedidos?grupo=HISTORIAL&page=2&size=10'
        '&estado=RETIRADA',
      );
    });
    test('lee un pedido del contrato', () {
      final p = Pedido.fromJson(
        pedidoFalso(
          'x1',
          'EXPIRADA_NO_SHOW',
          reembolsos: [
            {
              'reembolsoId': 'r1',
              'motivo': 'NO_RETIRO_30',
              'monto': 897,
              'estado': 'COMPLETADO',
              'completadoEn': '2026-09-24T21:05:00-03:00',
              'medio': 'MEDIO_PAGO_ORIGINAL',
            },
          ],
        ),
      );
      expect(p.total, 2990);
      expect(p.reembolsos.single.monto, 897);
      expect(p.retencionExpiraEn, isNull);
      expect(p.credencialDisponible, isFalse);
      expect(hora(p.limiteRetiro), '20:30');
    });
  });
}
