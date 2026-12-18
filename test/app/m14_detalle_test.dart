import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/tema.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/ubicacion/recordada.dart';

import '../apoyo/api_falsa.dart';
import 'descubrir_test.dart' show abrir, bolsa, direccionActual, pulsar;
import 'm11_compra_test.dart' show conCarrito;

const items = '/vecinos/me/carrito/items';
const detalle = '/vecino/descubrir/p2';

/// Bolsa cuya venta sigue abierta dos horas más.
Map<String, dynamic> oferta({int disponibles = 3}) => bolsa(
  2,
  fin: DateTime.now().toUtc().add(const Duration(hours: 2)).toIso8601String(),
)..['bolsasDisponibles'] = disponibles;

ApiFalsa conOferta({int disponibles = 3}) =>
    ApiFalsa()..cercanas.add(oferta(disponibles: disponibles));

int titulosPrincipales(WidgetTester t) =>
    t.widgetList<Titulo>(find.byType(Titulo)).where((x) => x.nivel == 1).length;

void main() {
  setUp(() {
    guardarAcceso(null);
    UbicacionRecordada.olvidar();
  });

  testWidgets('el visitante ve todo lo necesario para decidir (RF-19)', (
    t,
  ) async {
    final api = await abrir(t, direccion: detalle, api: conOferta());
    expect(titulosPrincipales(t), 1);
    expect(find.text('Bolsa 2'), findsOneWidget);
    expect(find.text('Panadería y pastelería'), findsOneWidget);
    expect(
      find.text('Puede incluir marraquetas, hallullas y berlines'),
      findsOneWidget,
    );
    expect(find.text('Gluten'), findsOneWidget);
    expect(find.text('Huevo'), findsOneWidget);
    expect(find.text(r'$3.990'), findsOneWidget);
    expect(find.text('−58 %'), findsOneWidget);
    expect(find.text(r'$9.500'), findsOneWidget);
    expect(find.text(r'$5.510'), findsOneWidget);
    expect(find.text('Quedan 3 bolsas'), findsOneWidget);
    expect(
      find.textContaining('Avenida Alemania 0410, Temuco · a 352 m'),
      findsOneWidget,
    );
    expect(find.textContaining('a más tardar a las 20:30'), findsOneWidget);
    expect(find.textContaining('se reembolsa el 30 %'), findsOneWidget);
    expect(find.textContaining('no puede cancelarse'), findsOneWidget);
    // Sin comuna en la dirección no se envía ninguna.
    expect(api.pedidos.last.url.queryParameters, isEmpty);

    // Sin cuenta, agregar lleva a entrar y vuelve al mismo detalle.
    await pulsar(t, find.text('Agregar al carrito'));
    expect(direccionActual(t), startsWith('/entrar'));
    expect(Uri.parse(direccionActual(t)).queryParameters['volver'], detalle);
    expect(api.contar('POST', items), 0);
  });

  testWidgets('sin ubicación no muestra distancia', (t) async {
    final api = ApiFalsa()
      ..detalles['p2'] = detalleFalso(oferta(), conDistancia: false);
    await abrir(t, direccion: detalle, api: api);
    expect(
      find.textContaining('Avenida Alemania 0410, Temuco'),
      findsOneWidget,
    );
    expect(find.textContaining(' · a '), findsNothing);
  });

  testWidgets('el vecino agrega con doble clic y retiene una sola bolsa', (
    t,
  ) async {
    final api = await abrir(
      t,
      direccion: detalle,
      rol: 'VECINO',
      api: conOferta(),
    );
    final boton = find.text('Agregar al carrito');
    await t.ensureVisible(boton);
    await t.tap(boton);
    await t.tap(boton, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(api.contar('POST', items), 1);
    expect(direccionActual(t), '/vecino/carrito');
  });

  testWidgets('si se agota al agregar, se informa y no se ofrece', (t) async {
    // El detalle aún dice 3, pero ya no queda ninguna (RF-19 A1).
    final api = conOferta(disponibles: 0)
      ..detalles['p2'] = detalleFalso(oferta());
    await abrir(t, direccion: detalle, rol: 'VECINO', api: api);
    await pulsar(t, find.text('Agregar al carrito'));
    expect(find.text('Esta bolsa se agotó.'), findsOneWidget);
    expect(find.text('Agregar al carrito'), findsNothing);
    expect(find.text('Ninguna'), findsOneWidget);
  });

  testWidgets('el comercio ve el detalle sin botón de compra', (t) async {
    await abrir(t, direccion: detalle, rol: 'COMERCIANTE', api: conOferta());
    expect(find.text('Bolsa 2'), findsOneWidget);
    expect(find.text('Agregar al carrito'), findsNothing);
  });

  final cerradas = {
    'agotada': (detalleFalso(oferta(disponibles: 0)), 'Esta bolsa se agotó.'),
    'con la venta cerrada': (
      detalleFalso(oferta(), agregable: false),
      'La venta de esta bolsa terminó.',
    ),
    // El horario ya terminó aunque el backend aún la ofrezca.
    'con el horario terminado': (
      detalleFalso(bolsa(2)),
      'La venta de esta bolsa terminó.',
    ),
  };
  for (final MapEntry(key: caso, value: (datos, aviso)) in cerradas.entries) {
    testWidgets('$caso no se puede agregar', (t) async {
      final api = ApiFalsa()..detalles['p2'] = datos;
      await abrir(t, direccion: detalle, rol: 'VECINO', api: api);
      expect(find.text(aviso), findsOneWidget);
      expect(find.text('Agregar al carrito'), findsNothing);
    });
  }

  for (final id in ['no-existe', 'invalido']) {
    testWidgets('el id $id muestra que no encontramos la bolsa', (t) async {
      await abrir(t, direccion: '/vecino/descubrir/$id', api: ApiFalsa());
      expect(find.text('No encontramos esta bolsa'), findsOneWidget);
      expect(titulosPrincipales(t), 1);
      await pulsar(t, find.text('Descubrir bolsas'));
      expect(direccionActual(t), '/vecino/descubrir');
    });
  }

  testWidgets('sin conexión permite reintentar', (t) async {
    final api = conOferta()
      ..fallo = {'estado': 500, 'mensaje': 'Ocurrió un error inesperado.'};
    await abrir(t, direccion: detalle, api: api);
    expect(find.text('Ocurrió un error inesperado.'), findsOneWidget);
    expect(titulosPrincipales(t), 1);
    api.fallo = null;
    await pulsar(t, find.text('Reintentar'));
    expect(find.text('Bolsa 2'), findsOneWidget);
  });

  testWidgets('volver regresa a la misma búsqueda de Descubrir', (t) async {
    await abrir(
      t,
      direccion: '$detalle?comuna=PADRE_LAS_CASAS&q=pan',
      api: conOferta(),
    );
    await pulsar(t, find.text('Volver a Descubrir'));
    expect(Uri.parse(direccionActual(t)).queryParameters, {
      'q': 'pan',
      'comuna': 'PADRE_LAS_CASAS',
    });
  });

  testWidgets('a 390 px cabe y el botón mide 44 px', (t) async {
    await abrir(
      t,
      direccion: detalle,
      rol: 'VECINO',
      api: conOferta(),
      tamano: const Size(390, 2400),
    );
    expect(t.takeException(), isNull);
    final boton = find.ancestor(
      of: find.text('Agregar al carrito'),
      matching: find.byType(TextButton),
    );
    expect(t.getSize(boton).height, greaterThanOrEqualTo(44));
    expect(t.getSize(boton).width, lessThanOrEqualTo(390));
  });

  group('pago (IU-06)', () {
    const pago = '/vecino/carrito/k1/pago';
    Map<String, dynamic> de(String id, List<String> lista) => {
      ...detalleFalso(oferta(), alergenos: lista),
      'publicacionId': id,
    };

    testWidgets('nombra los alérgenos declarados de cada bolsa', (t) async {
      final api = conCarrito()
        ..detalles['o0'] = de('o0', ['GLUTEN', 'LECHE_LACTOSA'])
        ..detalles['o1'] = de('o1', ['SIN_ALERGENOS_DECLARADOS']);
      await abrir(t, direccion: pago, rol: 'VECINO', api: api);
      expect(
        find.text(
          'Alérgenos declarados. Bolsa de pan 0: gluten, leche y lactosa; '
          'Bolsa de pan 1: sin alérgenos declarados. Si tienes alergias, '
          'consulta al comercio antes de pagar.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('pueden contener alérgenos'), findsNothing);
    });

    testWidgets('si no se puede leer una bolsa, queda el aviso general', (
      t,
    ) async {
      final api = conCarrito()..detalles['o0'] = de('o0', ['GLUTEN']);
      await abrir(t, direccion: pago, rol: 'VECINO', api: api);
      expect(
        find.text(
          'Las bolsas pueden contener alérgenos. Si tienes alergias, '
          'consulta al comercio antes de pagar.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Alérgenos declarados'), findsNothing);
      expect(find.textContaining('Pagar'), findsWidgets);
    });
  });
}
