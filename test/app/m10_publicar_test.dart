import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm4_pantallas_test.dart' show campo, pulsar;
import 'm5_similar_test.dart'
    show desactivado, elegir, listaEnfocada, mediodia, producto, texto;

const horarioLocal = {
  'horaCierre': '21:00',
  'horarioHabitualRetiro': {'inicio': '19:00', 'fin': '20:15'},
};

/// Abre la web como comercio. [preparar] cambia la API antes de cargar.
Future<ApiFalsa> abrirComercio(
  WidgetTester t,
  String ruta, {
  double ancho = 1280,
  void Function(ApiFalsa)? preparar,
}) async {
  t.view.physicalSize = Size(ancho, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final api = ApiFalsa()..plantillas['p1'] = producto('p1', 'Bolsa de pan');
  preparar?.call(api);
  guardarAcceso(tokenPrueba('COMERCIANTE', 600));
  await t.pumpWidget(
    Aplicacion(inicial: ruta, transporte: api.cliente, reloj: mediodia),
  );
  await t.pumpAndSettle();
  return api;
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('Usar en una bolsa sugiere valor, horario y límite', (t) async {
    final api = await abrirComercio(
      t,
      '/comercio/productos/p1',
      preparar: (a) => a.horario = horarioLocal,
    );
    await pulsar(t, find.text('Usar en una bolsa'));
    expect(find.text('Crear una bolsa'), findsWidgets);
    expect(find.text('Bolsa de pan'), findsOneWidget);
    expect(texto(1), '9.500');
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('20:15'), findsOneWidget);
    expect(find.textContaining('Tu local cierra a las 21:00'), findsOneWidget);

    await t.enterText(campo(0), '4');
    await t.enterText(campo(2), '2990');
    await t.pumpAndSettle();
    expect(find.text(r'$11.960'), findsOneWidget);
    expect(find.text('20:30'), findsOneWidget); // límite de retiro

    // El fin no ofrece horas después del cierre.
    await pulsar(t, find.byType(DropdownButtonFormField<String>).at(2));
    final menu = find.byType(Scrollable).last;
    await t.scrollUntilVisible(
      find.descendant(of: menu, matching: find.text('21:00')),
      100,
      scrollable: menu,
    );
    expect(find.text('21:00'), findsWidgets);
    expect(find.text('21:15'), findsNothing);
    await pulsar(t, find.text('20:45').last);
    expect(find.text('21:00'), findsOneWidget); // límite = cierre

    await pulsar(t, find.text('Revisar publicación'));
    expect(find.text('2 DE 2'), findsOneWidget);
    expect(desactivado('Publicar 4 bolsas'), isTrue);
    expect(api.contar('POST', '/comercios/me/publicaciones'), 0);
  });

  testWidgets('sin hora de cierre, el servidor avisa junto al fin', (t) async {
    final api = await abrirComercio(t, '/comercio/bolsas/nueva');
    expect(find.text('Elige un producto'), findsOneWidget);
    expect(find.textContaining('Tu local cierra'), findsNothing);
    await elegir(t, 0, 'Bolsa de pan');
    expect(texto(1), '9.500');
    await t.enterText(campo(0), '2');
    await t.enterText(campo(2), '4000');
    await elegir(t, 1, '20:00');
    await pulsar(t, find.byType(DropdownButtonFormField<String>).at(2));
    await t.scrollUntilVisible(
      find.text('21:00').last,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await pulsar(t, find.text('21:00').last);
    await pulsar(t, find.text('Revisar publicación'));
    expect(
      find.text('La ventana debe terminar antes del cierre del local.'),
      findsOneWidget,
    );
    expect(listaEnfocada(), isTrue);
    expect(find.text('1 DE 2'), findsOneWidget);
    expect(
      api.contar('POST', '/comercios/me/publicaciones/previsualizacion'),
      1,
    );
  });

  testWidgets('un corte al publicar se reintenta con la misma clave', (
    t,
  ) async {
    final api = await abrirComercio(
      t,
      '/comercio/bolsas/nueva?producto=p1',
      ancho: 390,
      preparar: (a) => a.horario = horarioLocal,
    );
    await t.enterText(campo(0), '1');
    await t.enterText(campo(2), '2990');
    await pulsar(t, find.text('Revisar publicación'));
    await pulsar(t, find.textContaining('Declaro que los productos'));
    api.fallo = {'estado': 500, 'mensaje': 'Falla interna'};
    await pulsar(t, find.text('Publicar 1 bolsa'));
    expect(find.text('Falla interna'), findsOneWidget);
    expect(find.text('2 DE 2'), findsOneWidget);
    api.fallo = null;
    await pulsar(t, find.text('Publicar 1 bolsa'));
    expect(find.text('Tu bolsa ya está publicada.'), findsOneWidget);
    final claves = [
      for (final r in api.pedidos)
        if (r.method == 'POST' && r.url.path.endsWith('/publicaciones'))
          r.headers['X-Idempotency-Key'],
    ];
    expect(claves, hasLength(2));
    expect(claves.toSet(), hasLength(1));
    expect(api.publicadas, hasLength(1));
  });

  testWidgets('sin productos guardados se pide guardar uno', (t) async {
    await abrirComercio(
      t,
      '/comercio/bolsas/nueva',
      preparar: (a) => a.plantillas.clear(),
    );
    expect(find.text('Primero guarda un producto'), findsOneWidget);
    await pulsar(t, find.text('Agregar producto'));
    expect(find.text('Guardar producto'), findsWidgets);
  });
}
