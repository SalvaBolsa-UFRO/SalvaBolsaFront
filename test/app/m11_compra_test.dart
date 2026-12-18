import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/screens/vecino/compra/carrito.dart';
import 'package:salvabolsa/screens/vecino/compra/pago.dart';
import 'package:salvabolsa/screens/vecino/rescates/credencial.dart';
import 'package:salvabolsa/services/pasarela/memoria.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import 'descubrir_test.dart' as descubrir show abrir, bolsa;
import 'm4_pantallas_test.dart' show abrir, ir, pulsar;

const items = '/vecinos/me/carrito/items';

String ruta(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).first))
        .routeInformationProvider
        .value
        .uri
        .path;

/// Carrito con un pedido de dos bolsas que vence en [minutos].
ApiFalsa conCarrito({int minutos = 9, Duration? vence}) {
  final api = ApiFalsa();
  api.carrito.add(
    pedidoFalso(
      'k1',
      'RESERVADA',
      precios: [2990, 3500],
      retencionExpiraEn: clock.now().add(vence ?? Duration(minutes: minutos)),
    ),
  );
  return api;
}

const condiciones = [
  'El contenido exacto es sorpresa',
  'Las bolsas pueden contener alérgenos',
  'Valor mínimo garantizado',
  'Retiras el',
  'Si no retiras antes de las',
  'Una vez pagada',
  'Pagarás',
];

Future<void> alternarAceptacion(WidgetTester t) async {
  for (final c in condiciones) {
    expect(find.textContaining(c), findsWidgets);
  }
  await pulsar(
    t,
    find.text('He leído y acepto todas las condiciones de compra'),
  );
}

void main() {
  setUp(() {
    guardarAcceso(null);
    salidas.clear();
  });

  group('agregar desde Descubrir', () {
    testWidgets('retiene la bolsa y abre el carrito; doble clic = 1', (
      t,
    ) async {
      final api = ApiFalsa()
        ..cercanas.addAll([descubrir.bolsa(2), descubrir.bolsa(3)]);
      await abrir(t, '/vecino/descubrir', 'VECINO', api: api);
      final boton = find.text('Agregar al carrito').first;
      await t.ensureVisible(boton);
      await t.pumpAndSettle();
      await t.tap(boton);
      await t.tap(boton, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(api.contar('POST', items), 1);
      final clave = api.pedidos
          .firstWhere((r) => r.url.path.endsWith(items))
          .headers['X-Idempotency-Key'];
      expect(clave, isNotNull);
      expect(ruta(t), '/vecino/carrito');
      expect(find.text('PASO 1 DE 2'), findsOneWidget);
      expect(find.text('Tu carrito'), findsWidgets);
      expect(
        find.text('Tienes 1 bolsa reservada (máximo 3 a la vez).'),
        findsOneWidget,
      );
      expect(
        find.textContaining(RegExp(r'Tiempo para pagar: (10:00|09:5\d)')),
        findsOneWidget,
      );
      expect(find.text('Bolsa 2'), findsOneWidget);
    });

    testWidgets('agotada o con el máximo: avisa junto al botón', (t) async {
      final api = ApiFalsa()
        ..cercanas.add(descubrir.bolsa(2)..['bolsasDisponibles'] = 0);
      await abrir(t, '/vecino/descubrir', 'VECINO', api: api);
      await pulsar(t, find.text('Agregar al carrito').first);
      expect(find.text('Esta bolsa ya no está disponible'), findsOneWidget);
      expect(find.text('Ir al carrito'), findsNothing);
      expect(ruta(t), '/vecino/descubrir');

      api.cercanas.first['bolsasDisponibles'] = 3;
      api.maxRetenidas = 0;
      await pulsar(t, find.text('Agregar al carrito').first);
      expect(
        find.text(
          'Ya tienes 3 bolsas retenidas; paga o libera una para continuar',
        ),
        findsOneWidget,
      );
      expect(api.carrito, isEmpty);
      expect(find.text('Ir al carrito'), findsOneWidget);
      await pulsar(t, find.text('Ir al carrito'));
      expect(ruta(t), '/vecino/carrito');
    });

    testWidgets('un visitante primero entra', (t) async {
      final api = ApiFalsa()..cercanas.add(descubrir.bolsa(2));
      await descubrir.abrir(
        t,
        direccion: '/vecino/descubrir?comuna=TEMUCO',
        api: api,
      );
      await pulsar(t, find.text('Agregar al carrito').first);
      expect(ruta(t), '/entrar');
      expect(api.contar('POST', items), 0);
    });

    testWidgets('un comercio no ve Agregar al carrito', (t) async {
      final api = ApiFalsa()..cercanas.add(descubrir.bolsa(2));
      await descubrir.abrir(
        t,
        direccion: '/vecino/descubrir?comuna=TEMUCO',
        rol: 'COMERCIANTE',
        api: api,
      );
      expect(find.text('Agregar al carrito'), findsNothing);
      expect(find.text('Ver bolsa'), findsWidgets);
    });
  });

  group('carrito', () {
    testWidgets('quitar una bolsa y vaciar con confirmación', (t) async {
      final api = await abrir(
        t,
        '/vecino/carrito',
        'VECINO',
        api: conCarrito(),
      );
      expect(
        find.text('Tienes 2 bolsas reservadas (máximo 3 a la vez).'),
        findsOneWidget,
      );
      expect(find.text(r'$6.490'), findsOneWidget);
      expect(
        find.text('Retiro 24 sep, 19:00–20:15 · hasta las 20:30'),
        findsOne,
      );

      await pulsar(t, find.text('Quitar').first);
      expect(api.contar('DELETE', '$items/k1-0'), 1);
      expect(find.text('Quitaste Bolsa de pan 0 del carrito.'), findsOneWidget);
      expect(
        find.text('Tienes 1 bolsa reservada (máximo 3 a la vez).'),
        findsOneWidget,
      );
      expect(find.text(r'$3.500'), findsWidgets);

      await pulsar(t, find.text('Vaciar carrito'));
      expect(api.contar('DELETE', '/vecinos/me/carrito'), 0);
      await pulsar(t, find.text('No, mantener'));
      await pulsar(t, find.text('Vaciar carrito'));
      await pulsar(t, find.text('Sí, vaciar'));
      expect(api.contar('DELETE', '/vecinos/me/carrito'), 1);
      expect(find.text('Tu carrito está vacío'), findsOneWidget);
      expect(
        find.text('Vaciaste el carrito. Las bolsas volvieron a la venta.'),
        findsOneWidget,
      );
    });

    testWidgets('al vencer la retención se avisa y se actualiza', (t) async {
      final api = await abrir(
        t,
        '/vecino/carrito',
        'VECINO',
        api: conCarrito(vence: const Duration(seconds: 3)),
      );
      expect(find.text('Tiempo para pagar: 00:03'), findsOneWidget);
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Se acabó el tiempo para pagar y las bolsas volvieron a la venta.',
        ),
        findsOneWidget,
      );
      expect(api.contar('GET', '/vecinos/me/carrito'), 2);
      expect(find.text('Tu carrito está vacío'), findsOneWidget);
    });
  });

  group('pago', () {
    testWidgets(
      'se puede desmarcar y un cambio de pedido exige volver a aceptar',
      (t) async {
        final api = conCarrito();
        await abrir(t, '/vecino/carrito/k1/pago', 'VECINO', api: api);
        final pagar = find.text(r'Pagar $6.490');
        final aviso = find.text(
          'Acepta las condiciones de compra para continuar.',
        );
        await alternarAceptacion(t);
        await alternarAceptacion(t);
        await pulsar(t, pagar);
        expect(aviso, findsOneWidget);
        await alternarAceptacion(t);
        expect(aviso, findsNothing);
        await pulsar(t, find.text('Volver al carrito'));
        api.carrito.single['comercio']['direccion'] = 'Las Flores 100';
        await pulsar(t, find.text('Ir a pagar'));
        expect(find.textContaining('Las Flores 100'), findsOneWidget);
        await pulsar(t, pagar);
        expect(aviso, findsOneWidget);
        expect(api.contar('POST', '/vecinos/me/pedidos/k1/pago'), 0);
      },
    );

    testWidgets(
      'una aceptación confirma las siete condiciones y abre un solo pago',
      (t) async {
        final api = await abrir(
          t,
          '/vecino/carrito/k1/pago',
          'VECINO',
          api: conCarrito(),
        );
        final pago = '/vecinos/me/pedidos/k1/pago';
        expect(find.text('PASO 2 DE 2'), findsOneWidget);
        expect(
          find.text('Tienes 2 bolsas reservadas (máximo 3 a la vez).'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Valor mínimo garantizado: \$19.000'),
          findsOne,
        );
        expect(
          find.textContaining(
            'al cierre del local (21:00) se reembolsa el 30 %',
          ),
          findsOneWidget,
        );
        await pulsar(t, find.text(r'Pagar $6.490'));
        expect(
          find.text('Acepta las condiciones de compra para continuar.'),
          findsOneWidget,
        );
        expect(api.contar('POST', pago), 0);

        // La aceptación se conserva al volver al paso 1 (IU-04).
        await alternarAceptacion(t);
        await pulsar(t, find.text('Volver al carrito'));
        await pulsar(t, find.text('Ir a pagar'));
        expect(ruta(t), '/vecino/carrito/k1/pago');

        final boton = find.text(r'Pagar $6.490');
        await t.ensureVisible(boton);
        await t.pumpAndSettle();
        await t.tap(boton);
        await t.tap(boton, warnIfMissed: false);
        await t.pumpAndSettle();
        expect(api.contar('POST', pago), 1);
        expect(salidas, ['https://pasarela.example/checkout/ps_k1']);
        final cuerpo = jsonDecode(
          api.pedidos.lastWhere((r) => r.url.path.endsWith(pago)).body,
        );
        expect(
          cuerpo['urlRetorno'],
          'http://localhost/vecino/carrito/k1/resultado',
        );
        expect((cuerpo['aceptaciones'] as Map).values, everyElement(true));
        expect((cuerpo['aceptaciones'] as Map).length, 7);
        expect(find.text('Abriendo la pasarela…'), findsOneWidget);
      },
    );

    testWidgets('pasarela caída: avisa y reintenta con la misma clave', (
      t,
    ) async {
      final api = conCarrito()..pasarelaCaida = true;
      await abrir(t, '/vecino/carrito/k1/pago', 'VECINO', api: api);
      await alternarAceptacion(t);
      await pulsar(t, find.text(r'Pagar $6.490'));
      expect(find.textContaining('pasarela de pago no está'), findsOneWidget);
      expect(salidas, isEmpty);
      api.pasarelaCaida = false;
      await pulsar(t, find.text(r'Pagar $6.490'));
      final claves = api.pedidos
          .where((r) => r.url.path.endsWith('/pago'))
          .map((r) => r.headers['X-Idempotency-Key'])
          .toList();
      expect(claves, hasLength(2));
      expect(claves[0], claves[1]);
      expect(salidas, hasLength(1));
    });

    testWidgets('sin el pedido en el carrito lleva a Mis rescates', (t) async {
      await abrir(t, '/vecino/carrito/zz/pago', 'VECINO');
      expect(find.text('Este pedido ya no está en tu carrito'), findsOne);
      await pulsar(t, find.text('Ir a Mis rescates'));
      expect(ruta(t), '/vecino/rescates');
    });
  });

  group('vuelta de la pasarela', () {
    testWidgets('aprobado: lleva a la credencial', (t) async {
      final api = ApiFalsa()..rescates.add(pedidoFalso('k1', 'CONFIRMADA'));
      await abrir(t, '/vecino/carrito/k1/resultado', 'VECINO', api: api);
      expect(find.text('Pago aprobado'), findsOneWidget);
      await pulsar(t, find.text('Ver credencial de retiro'));
      expect(ruta(t), '/vecino/rescates/k1/credencial');
      expect(find.text('482913'), findsOneWidget);
    });

    testWidgets('rechazado: permite intentar de nuevo', (t) async {
      final api = conCarrito();
      api.carrito.first['pago'] = {'estado': 'RECHAZADO', 'pagoTardio': false};
      await abrir(t, '/vecino/carrito/k1/resultado', 'VECINO', api: api);
      expect(find.text('El pago fue rechazado'), findsOneWidget);
      await pulsar(t, find.text('Intentar de nuevo'));
      expect(ruta(t), '/vecino/carrito/k1/pago');
    });

    testWidgets('pendiente: consulta cada 2 s y luego deja actualizar', (
      t,
    ) async {
      final api = await abrir(
        t,
        '/vecino/carrito/k1/resultado',
        'VECINO',
        api: conCarrito(),
      );
      expect(find.text('Esperando la confirmación del pago'), findsOneWidget);
      expect(find.text('Actualizar'), findsNothing);
      for (var i = 0; i < 16; i++) {
        await t.pump(const Duration(seconds: 2));
      }
      await t.pumpAndSettle();
      expect(api.contar('GET', '/vecinos/me/pedidos/k1'), 15);
      expect(find.text('Actualizar'), findsOneWidget);

      api.rescates.add(pedidoFalso('k1', 'CONFIRMADA'));
      api.carrito.clear();
      await pulsar(t, find.text('Actualizar'));
      expect(find.text('Pago aprobado'), findsOneWidget);
    });

    testWidgets('reembolso total y tiempo acabado', (t) async {
      final api = ApiFalsa()
        ..rescates.addAll([
          pedidoFalso('r1', 'CANCELADA_REEMBOLSADA'),
          pedidoFalso('a1', 'ANULADA'),
        ]);
      await abrir(t, '/vecino/carrito/r1/resultado', 'VECINO', api: api);
      expect(find.text('Tu pago llegó tarde'), findsOneWidget);
      ir(t, '/vecino/carrito/a1/resultado');
      await t.pumpAndSettle();
      expect(find.text('Se acabó el tiempo para pagar'), findsOneWidget);
    });
  });

  testWidgets('a 360 px no hay desbordes ni controles bajo 44 px', (t) async {
    final api = conCarrito()..rescates.add(pedidoFalso('c1', 'CONFIRMADA'));
    await abrir(t, '/vecino/carrito', 'VECINO', api: api);
    t.view.physicalSize = const Size(360, 1600);
    for (final r in [
      '/vecino/carrito',
      '/vecino/carrito/k1/pago',
      '/vecino/rescates/c1/credencial',
    ]) {
      ir(t, r);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: r);
      final pagina = find.byWidgetPredicate(
        (w) => w is PaginaCarrito || w is PaginaPago || w is PaginaCredencial,
      );
      for (final b
          in find
              .descendant(of: pagina, matching: find.byType(TextButton))
              .evaluate()) {
        expect(
          t.getSize(find.byWidget(b.widget)).height,
          greaterThanOrEqualTo(44),
          reason: r,
        );
      }
    }
  });

  group('credencial', () {
    testWidgets('muestra QR, código y datos; pantalla completa', (t) async {
      final api = ApiFalsa()..rescates.add(pedidoFalso('k1', 'CONFIRMADA'));
      api.credenciales['k1'] = credencialFalsa(
        api.rescates.first,
        venceAntes: true,
        expiraEn: clock.now().add(const Duration(seconds: 5)),
      );
      await abrir(t, '/vecino/rescates/k1/credencial', 'VECINO', api: api);
      expect(find.text('Credencial de retiro'), findsWidgets);
      expect(find.text('482913'), findsOneWidget);
      expect(find.text('Av. Alemania 0845, Temuco'), findsOneWidget);
      expect(find.text('24 sep, 19:00–20:15'), findsOneWidget);
      expect(find.text('20:30'), findsOneWidget);
      expect(find.textContaining('vence antes del límite'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Código QR de retiro del pedido P-20260924-k1'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('4 8 2 9 1 3')), findsWidgets);

      await pulsar(t, find.text('Ver a pantalla completa'));
      expect(find.text('Retiro hasta las 20:30'), findsOneWidget);
      await pulsar(t, find.text('Cerrar'));
      expect(find.text('Retiro hasta las 20:30'), findsNothing);

      // Al vencer se pide otra.
      await t.pump(const Duration(seconds: 7));
      await t.pumpAndSettle();
      expect(api.contar('GET', '/vecinos/me/pedidos/k1/credencial'), 2);
    });

    testWidgets('copia el código de respaldo de un toque', (t) async {
      String? copiado;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (llamada) async {
          if (llamada.method == 'Clipboard.setData') {
            copiado = (llamada.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final api = ApiFalsa()..rescates.add(pedidoFalso('k1', 'CONFIRMADA'));
      await abrir(t, '/vecino/rescates/k1/credencial', 'VECINO', api: api);
      await pulsar(t, find.text('Copiar código'));
      expect(copiado, '482913');
      expect(find.text('Código copiado'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Copiar código'), findsOneWidget);

      // También a pantalla completa.
      copiado = null;
      await pulsar(t, find.text('Ver a pantalla completa'));
      await pulsar(t, find.text('Copiar código').last);
      expect(copiado, '482913');
    });

    testWidgets('ajena, inexistente o resuelta: no se muestra', (t) async {
      final api = ApiFalsa()..rescates.add(pedidoFalso('h4', 'RETIRADA'));
      await abrir(t, '/vecino/rescates/ajeno/credencial', 'VECINO', api: api);
      expect(find.text('No encontramos esta credencial'), findsOneWidget);
      ir(t, '/vecino/rescates/nada/credencial');
      await t.pumpAndSettle();
      expect(find.text('No encontramos esta credencial'), findsOneWidget);
      ir(t, '/vecino/rescates/h4/credencial');
      await t.pumpAndSettle();
      expect(find.text('Este pedido ya fue resuelto'), findsOneWidget);
      expect(find.text('482913'), findsNothing);
    });
  });
}
