import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/models/bolsa_cercana.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/ubicacion/recordada.dart';
import 'package:salvabolsa/services/ubicacion/ubicacion.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;

const ruta = '/publicaciones/cercanas';

Map<String, dynamic> bolsa(
  int n, {
  String categoria = 'PANADERIA_PASTELERIA',
  String comercio = 'Panadería Los Aromos',
  String fin = '2026-12-04T20:15:00-03:00',
}) => {
  'publicacionId': 'p$n',
  'nombre': 'Bolsa $n',
  'categoria': categoria,
  'comercio': {
    'comercioId': 'c$n',
    'nombreComercial': comercio,
    'direccion': 'Avenida Alemania 0410',
    'comuna': 'TEMUCO',
    'ubicacion': {'lat': -38.7, 'lng': -72.6},
  },
  'distanciaMetros': 350 + n,
  'bolsasDisponibles': n == 1 ? 1 : 3,
  'precioRemate': 3990,
  'valorMinimoGarantizado': 9500,
  'descuentoPorcentaje': 58,
  'ventana': {
    'inicio': '2026-12-04T19:00:00-03:00',
    'fin': fin,
    'limiteRetiro': '2026-12-04T20:30:00-03:00',
    'corteCierre': '2026-12-04T21:00:00-03:00',
  },
};

Future<ApiFalsa> abrir(
  WidgetTester t, {
  String direccion = '/vecino/descubrir',
  String? rol,
  ApiFalsa? api,
  Size tamano = const Size(1280, 2400),
}) async {
  t.view.physicalSize = tamano;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final falsa = api ?? ApiFalsa();
  guardarAcceso(rol == null ? null : tokenPrueba(rol, 3600));
  await t.pumpWidget(Aplicacion(inicial: direccion, transporte: falsa.cliente));
  await t.pumpAndSettle();
  return falsa;
}

List<Uri> consultas(ApiFalsa api) => [
  for (final r in api.pedidos)
    if (r.url.path.replaceFirst('/api/v1', '') == ruta) r.url,
];

Future<void> pulsar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder chip(String nombre) => find.widgetWithText(TextButton, nombre);

String direccionActual(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).first)).state.uri.toString();

void main() {
  setUp(() {
    guardarAcceso(null);
    responderUbicacion = () async => null;
    responderPermiso = () async => false;
    UbicacionRecordada.olvidar();
  });

  testWidgets('visitante sin permiso elige una comuna y ve las tarjetas', (
    t,
  ) async {
    final api = ApiFalsa()
      ..cercanas.addAll([bolsa(1), bolsa(2), bolsa(3, categoria: 'LACTEOS')]);
    await abrir(t, api: api);
    expect(find.text('Descubre bolsas cerca de ti'), findsOneWidget);
    expect(
      find.text(
        'No pudimos usar tu ubicación. '
        'Elige una comuna para ver bolsas cercanas.',
      ),
      findsOneWidget,
    );
    // Sin origen no se consulta al backend ni se muestran filtros.
    expect(consultas(api), isEmpty);
    expect(find.text('Buscar comercio'), findsNothing);

    await pulsar(t, find.text('Elige una comuna'));
    await pulsar(t, find.text('Temuco').last);
    expect(direccionActual(t), '/vecino/descubrir?comuna=TEMUCO');
    expect(consultas(api).single.queryParameters['comuna'], 'TEMUCO');
    expect(
      find.textContaining('Distancias aproximadas, según la comuna elegida.'),
      findsOneWidget,
    );
    expect(find.text('3 ofertas'), findsOneWidget);
    expect(find.text('Panadería Los Aromos'), findsNWidgets(3));
    expect(find.text('−58 %'), findsNWidgets(3));
    expect(find.text('Queda 1 bolsa'), findsOneWidget);
    expect(find.text(r'$3.990'), findsNWidgets(3));
    expect(find.text('Valor mínimo garantizado: \$9.500'), findsNWidgets(3));
    expect(
      find.textContaining('19:00–20:15', findRichText: true),
      findsNWidgets(3),
    );
    expect(
      find.textContaining('Retiro hasta las 20:30', findRichText: true),
      findsNWidgets(3),
    );
    expect(find.textContaining('351 m', findRichText: true), findsOneWidget);

    // "Ver bolsa" abre el detalle con la misma comuna, para la distancia.
    await pulsar(t, find.text('Ver bolsa').first);
    expect(direccionActual(t), '/vecino/descubrir/p1?comuna=TEMUCO');
    final detalle = api.pedidos.last.url;
    expect(detalle.path, endsWith('/publicaciones/p1'));
    expect(detalle.queryParameters['comuna'], 'TEMUCO');
    expect(find.text('Volver a Descubrir'), findsOneWidget);
  });

  testWidgets('la comuna de la dirección se usa sin pedir la ubicación', (
    t,
  ) async {
    var preguntas = 0;
    responderUbicacion = () async {
      preguntas++;
      return const Posicion(-38.73, -72.59);
    };
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(
      t,
      direccion: '/vecino/descubrir?comuna=PADRE_LAS_CASAS',
      api: api,
    );
    expect(preguntas, 0);
    expect(consultas(api).single.queryParameters['comuna'], 'PADRE_LAS_CASAS');

    // Con permiso, la ubicación vale más que la comuna.
    await pulsar(t, find.text('Usar mi ubicación'));
    expect(preguntas, 1);
    expect(find.text('Distancias desde tu ubicación.'), findsOneWidget);
    final ultima = consultas(api).last.queryParameters;
    expect(ultima['lat'], '-38.73');
    expect(ultima.containsKey('comuna'), isFalse);
    expect(find.text('Usar mi ubicación'), findsNothing);
  });

  testWidgets('fuera de la zona piloto ofrece elegir una comuna', (t) async {
    responderUbicacion = () async => const Posicion(-33.45, -70.66);
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, api: api);
    expect(
      find.text('Salva Bolsa opera solo en Temuco y Padre Las Casas'),
      findsOneWidget,
    );
    await pulsar(t, find.text('Ver Padre Las Casas'));
    expect(direccionActual(t), '/vecino/descubrir?comuna=PADRE_LAS_CASAS');
    expect(find.text('1 oferta'), findsOneWidget);
  });

  testWidgets('vecino: usa la comuna de su perfil y puede dejar el GPS', (
    t,
  ) async {
    final respuesta = Completer<Posicion?>();
    responderUbicacion = () => respuesta.future;
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, rol: 'VECINO', api: api);
    // Mientras el navegador pregunta no se consulta y no hay lista de comunas.
    expect(
      find.text('Buscando tu ubicación. Tu navegador puede pedirte permiso.'),
      findsOneWidget,
    );
    expect(find.text('Elige una comuna'), findsNothing);
    expect(consultas(api), isEmpty);

    await pulsar(t, find.text('Usar la comuna de mi perfil'));
    expect(
      find.text('Distancias aproximadas, según la comuna de tu perfil.'),
      findsOneWidget,
    );
    final pedido = api.pedidos.lastWhere(
      (r) => r.url.path.replaceFirst('/api/v1', '') == ruta,
    );
    expect(pedido.headers['Authorization'], startsWith('Bearer '));
    expect(pedido.url.queryParameters.keys, isNot(contains('lat')));
    expect(pedido.url.queryParameters.keys, isNot(contains('comuna')));

    // Una respuesta tardía del navegador ya no cambia nada.
    respuesta.complete(const Posicion(-38.73, -72.59));
    await t.pumpAndSettle();
    expect(consultas(api), hasLength(1));
    expect(find.text('Usar mi ubicación'), findsOneWidget);
  });

  testWidgets('busca mientras se escribe, con una pausa', (t) async {
    final api = ApiFalsa()
      ..cercanas.addAll([
        bolsa(1),
        bolsa(2, comercio: 'Almacén Don Manuel', categoria: 'ABARROTES'),
      ]);
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    expect(find.text('2 ofertas'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'arom');
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField), 'aromos');
    await t.pump(const Duration(milliseconds: 200));
    expect(consultas(api), hasLength(1));
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpAndSettle();
    expect(consultas(api), hasLength(2));
    expect(consultas(api).last.queryParameters['q'], 'aromos');
    expect(find.text('1 oferta'), findsOneWidget);
    expect(direccionActual(t), '/vecino/descubrir?q=aromos&comuna=TEMUCO');

    // Lácteos no coincide: estado vacío con su acción.
    await pulsar(t, find.text('Lácteos'));
    expect(consultas(api).last.queryParametersAll['categorias'], ['LACTEOS']);
    expect(find.text('Ninguna oferta coincide'), findsOneWidget);
    await pulsar(t, find.text('Quitar filtros'));
    expect(find.text('2 ofertas'), findsOneWidget);
    expect(direccionActual(t), '/vecino/descubrir?comuna=TEMUCO');
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('categorías marcadas y combinadas', (t) async {
    final api = ApiFalsa()
      ..cercanas.addAll([
        bolsa(1),
        bolsa(2, categoria: 'LACTEOS'),
        bolsa(3, categoria: 'FIAMBRERIA'),
      ]);
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    final semantica = t.ensureSemantics();
    await pulsar(t, chip('Fiambrería'));
    await pulsar(t, chip('Lácteos'));
    expect(consultas(api).last.queryParametersAll['categorias'], [
      'LACTEOS',
      'FIAMBRERIA',
    ]);
    expect(find.text('2 ofertas'), findsOneWidget);
    expect(
      t.getSemantics(chip('Lácteos')),
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
        hasCheckedState: true,
        isChecked: true,
        label: 'Lácteos',
      ),
    );
    await pulsar(t, chip('Lácteos'));
    expect(consultas(api).last.queryParametersAll['categorias'], [
      'FIAMBRERIA',
    ]);
    semantica.dispose();
  });

  testWidgets('pasa de página y el foco va a los resultados', (t) async {
    final api = ApiFalsa()
      ..cercanas.addAll([for (var n = 1; n <= 13; n++) bolsa(n)]);
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    expect(find.text('13 ofertas'), findsOneWidget);
    expect(find.text('Página 1 de 2'), findsOneWidget);
    expect(find.text('Anterior'), findsNothing);
    await pulsar(t, find.text('Siguiente'));
    expect(consultas(api).last.queryParameters['page'], '1');
    expect(direccionActual(t), '/vecino/descubrir?comuna=TEMUCO&pagina=2');
    expect(find.text('Página 2 de 2'), findsOneWidget);
    expect(find.text('Ver bolsa'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'Resultados');

    // Una página que ya no tiene ofertas lleva a la primera.
    api.cercanas.removeRange(10, 13);
    GoRouter.of(t.element(find.byType(Scaffold).first))
        .go('/vecino/descubrir?comuna=TEMUCO');
    await t.pumpAndSettle();
    GoRouter.of(t.element(find.byType(Scaffold).first))
        .go('/vecino/descubrir?comuna=TEMUCO&pagina=2');
    await t.pumpAndSettle();
    expect(find.text('No hay ofertas en esta página'), findsOneWidget);
    await pulsar(t, find.text('Ir a la primera página'));
    expect(find.text('10 ofertas'), findsOneWidget);
  });

  testWidgets('quita la oferta al vencer y se actualiza cada 30 s', (t) async {
    final api = ApiFalsa()
      ..horaServidor = '2026-12-04T20:14:00-03:00'
      ..cercanas.addAll([
        bolsa(1, fin: '2026-12-04T20:15:00-03:00'),
        bolsa(2, fin: '2026-12-04T21:00:00-03:00'),
      ]);
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    expect(find.text('2 ofertas'), findsOneWidget);

    // A los 30 s se pide otra vez (RNF-06), aunque nada haya cambiado.
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expect(consultas(api), hasLength(2));

    // Al terminar el horario de la primera, se pide la lista sin ella.
    api.cercanas.removeAt(0);
    api.horaServidor = '2026-12-04T20:15:00-03:00';
    await t.pump(const Duration(seconds: 31));
    await t.pumpAndSettle();
    expect(find.text('1 oferta'), findsOneWidget);
    expect(find.text('Bolsa 1'), findsNothing);
  });

  testWidgets('sin bolsas sugiere otra comuna o volver a buscar', (t) async {
    final api = ApiFalsa();
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    expect(find.text('No hay bolsas disponibles ahora'), findsOneWidget);
    await pulsar(t, find.text('Volver a buscar'));
    expect(consultas(api), hasLength(2));
    api.cercanas.add(bolsa(1));
    await pulsar(t, find.text('Ver bolsas en Padre Las Casas'));
    expect(direccionActual(t), '/vecino/descubrir?comuna=PADRE_LAS_CASAS');
    expect(find.text('1 oferta'), findsOneWidget);
  });

  testWidgets('un error se puede reintentar sin perder los filtros', (t) async {
    final api = ApiFalsa()
      ..cercanas.add(bolsa(1))
      ..fallo = {'estado': 500, 'mensaje': 'Ocurrió un error inesperado.'};
    await abrir(t, direccion: '/vecino/descubrir?comuna=TEMUCO', api: api);
    expect(find.text('Ocurrió un error inesperado.'), findsOneWidget);
    api.fallo = null;
    await pulsar(t, find.text('Reintentar'));
    expect(find.text('1 oferta'), findsOneWidget);
    // Un refresco que falla no tapa la lista que ya se ve.
    api.fallo = {'estado': 500, 'mensaje': 'Ocurrió un error inesperado.'};
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expect(find.text('1 oferta'), findsOneWidget);
    expect(find.text('Ocurrió un error inesperado.'), findsNothing);
  });

  testWidgets('a 390 px las tarjetas caben y los controles miden 44 px', (
    t,
  ) async {
    final api = ApiFalsa()..cercanas.addAll([bolsa(1), bolsa(2)]);
    await abrir(
      t,
      direccion: '/vecino/descubrir?comuna=TEMUCO',
      api: api,
      tamano: const Size(390, 3000),
    );
    expect(t.takeException(), isNull);
    for (final texto in ['Ver bolsa', 'Lácteos', 'Usar mi ubicación']) {
      final boton = find.ancestor(
        of: find.text(texto).first,
        matching: find.byType(TextButton),
      );
      expect(t.getSize(boton).height, greaterThanOrEqualTo(44), reason: texto);
    }
    expect(t.getSize(find.byType(TextField)).height, greaterThanOrEqualTo(44));
  });

  http.Request pedidoDetalle(ApiFalsa api) => api.pedidos.lastWhere(
    (r) => r.url.path.replaceFirst('/api/v1', '') == '/publicaciones/p1',
  );

  Uri detalleBolsa(ApiFalsa api) => pedidoDetalle(api).url;

  testWidgets('tras usar el GPS, el detalle mide desde la misma ubicación', (
    t,
  ) async {
    responderUbicacion = () async => const Posicion(-38.73, -72.59);
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, api: api);
    expect(find.text('Distancias desde tu ubicación.'), findsOneWidget);
    await pulsar(t, find.text('Ver bolsa'));
    expect(direccionActual(t), '/vecino/descubrir/p1');
    final consulta = detalleBolsa(api).queryParameters;
    expect(consulta['lat'], '-38.73');
    expect(consulta['lng'], '-72.59');
    expect(consulta.containsKey('comuna'), isFalse);
    // La posición no queda en la dirección.
    expect(direccionActual(t), isNot(contains('-38')));
    expect(find.text('Bolsa 1'), findsOneWidget);
  });

  testWidgets(
    'tras recargar, con permiso ya dado, pide la posición sin preguntar',
    (t) async {
      var preguntas = 0;
      responderPermiso = () async => true;
      responderUbicacion = () async {
        preguntas++;
        return const Posicion(-38.74, -72.6);
      };
      final api = ApiFalsa()..cercanas.add(bolsa(1));
      await abrir(t, direccion: '/vecino/descubrir/p1', api: api);
      expect(preguntas, 1);
      expect(detalleBolsa(api).queryParameters['lat'], '-38.74');
    },
  );

  testWidgets('sin permiso, el detalle no pregunta y usa la comuna', (t) async {
    var preguntas = 0;
    responderUbicacion = () async {
      preguntas++;
      return const Posicion(-38.74, -72.6);
    };
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, direccion: '/vecino/descubrir/p1?comuna=TEMUCO', api: api);
    expect(preguntas, 0);
    expect(detalleBolsa(api).queryParameters, {'comuna': 'TEMUCO'});
  });

  testWidgets('la comuna elegida en Descubrir manda en el detalle', (t) async {
    responderPermiso = () async => true;
    responderUbicacion = () async => const Posicion(-38.73, -72.59);
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, api: api);
    await pulsar(t, find.text('Elige una comuna'));
    await pulsar(t, find.text('Temuco').last);
    expect(consultas(api).last.queryParameters['comuna'], 'TEMUCO');
    await pulsar(t, find.text('Ver bolsa'));
    expect(detalleBolsa(api).queryParameters, {'comuna': 'TEMUCO'});
  });

  testWidgets('vecino con GPS envía la posición; sin GPS, su perfil', (
    t,
  ) async {
    responderUbicacion = () async => const Posicion(-38.73, -72.59);
    final api = ApiFalsa()..cercanas.add(bolsa(1));
    await abrir(t, rol: 'VECINO', api: api);
    await pulsar(t, find.text('Ver bolsa'));
    expect(detalleBolsa(api).queryParameters['lat'], '-38.73');
    expect(pedidoDetalle(api).headers['Authorization'], startsWith('Bearer '));

    // Vuelve a Descubrir y deja el GPS: el detalle usa la comuna del perfil.
    await pulsar(t, find.text('Volver a Descubrir'));
    await pulsar(t, find.text('Usar la comuna de mi perfil'));
    final antes = api.pedidos.length;
    await pulsar(t, find.text('Ver bolsa'));
    expect(api.pedidos.length, greaterThan(antes));
    expect(detalleBolsa(api).queryParameters, isEmpty);
  });
}
