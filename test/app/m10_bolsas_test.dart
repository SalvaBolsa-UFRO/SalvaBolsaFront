import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../m10_bolsas_reglas_test.dart' show publicacionJson;
import 'm4_pantallas_test.dart' show campo, ir, pulsar;
import 'm10_publicar_test.dart' show abrirComercio;
import 'm5_similar_test.dart' show similar;

Map<String, dynamic> deHoy(Map<String, dynamic> p) => {
  ...p,
  'fecha': '2026-12-04',
};

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('lista con cantidades, pedidos y acciones (RF-11)', (t) async {
    final api = await abrirComercio(
      t,
      '/comercio/bolsas',
      preparar: (a) => a.publicadas
        ..['o1'] = deHoy(publicacionJson('o1', disponible: 3, reservada: 1))
        ..['o2'] = deHoy(
          publicacionJson(
            'o2',
            nombre: 'Bolsa de fruta',
            disponible: 0,
            reservada: 2,
            ventaAbierta: false,
            pedidos: const [],
          ),
        ),
    );
    expect(api.pedidos.last.url.queryParameters['fecha'], '2026-12-04');
    expect(find.text('Bolsa de pan'), findsOneWidget);
    expect(find.text('Disponibles: 3'), findsOneWidget);
    expect(find.text('Reservadas: 1'), findsOneWidget);
    expect(find.text('Retiro 19:00–20:15 · límite 20:30'), findsNWidgets(2));
    expect(find.text('Venta cerrada'), findsOneWidget);
    expect(find.textContaining('Camila R. · 1 bolsa'), findsOneWidget);
    expect(find.bySemanticsLabel('Validar retiro de Camila R.'), findsOneWidget);
    // Sin disponibles no se ofrece despublicar (A2).
    expect(find.text('Despublicar'), findsOneWidget);
    expect(find.text('Crear una similar'), findsNWidgets(2));

    // Despublicar más de las disponibles: se limita a 3 (A1).
    await pulsar(t, find.text('Despublicar'));
    expect(find.text('¿Despublicar bolsas?'), findsOneWidget);
    await t.enterText(campo(0), '5');
    await pulsar(t, find.text('Sí, despublicar'));
    expect(find.text('Despublicamos 3 bolsas.'), findsOneWidget);
    expect(find.text('Despublicadas: 3'), findsOneWidget);
    expect(find.text('Despublicar'), findsNothing);

    api.similares['o2'] = similar('p1', '19:00', '20:15');
    await pulsar(t, find.text('Crear una similar').first);
    expect(find.text('Crear una bolsa similar'), findsWidgets);
  });

  testWidgets('otro día y lista vacía con acción sugerida', (t) async {
    final api = await abrirComercio(t, '/comercio/bolsas', ancho: 390);
    expect(find.text('Hoy no has publicado bolsas'), findsOneWidget);
    await pulsar(t, find.byType(DropdownButtonFormField<String>));
    await pulsar(t, find.text('Ayer').last);
    expect(api.pedidos.last.url.queryParameters['fecha'], '2026-12-03');
    expect(find.text('Ese día no publicaste bolsas'), findsOneWidget);
    await pulsar(t, find.text('Crear una bolsa').last);
    expect(find.text('1 DE 2'), findsOneWidget);
  });

  testWidgets('detalle, despublicar y errores', (t) async {
    final api = await abrirComercio(
      t,
      '/comercio/bolsas/o1',
      preparar: (a) =>
          a.publicadas['o1'] = deHoy(publicacionJson('o1', disponible: 1)),
    );
    expect(find.text('Bolsa de pan'), findsOneWidget);
    expect(find.text('4 dic, 19:00–20:15'), findsOneWidget);
    expect(find.text('Camila R. · 1 bolsa · P-20261204-0001'), findsOneWidget);
    await pulsar(t, find.text('Despublicar'));
    expect(
      find.text(
        'Hay 1 bolsa disponible. Si pides más, se despublican '
        'solo esas.',
      ),
      findsOneWidget,
    );
    // El servidor rechaza si ya no quedan (409).
    (api.publicadas['o1']!['conteo'] as Map)['disponible'] = 0;
    await pulsar(t, find.text('Sí, despublicar'));
    expect(
      find.text('No hay bolsas disponibles para despublicar'),
      findsOneWidget,
    );
    await pulsar(t, find.text('Cancelar'));

    for (final id in ['ajena', 'nada', 'invalido']) {
      ir(t, '/comercio/bolsas/$id');
      await t.pumpAndSettle();
      expect(find.text('No encontramos esta publicación'), findsOneWidget);
    }
    api.fallo = {'estado': 500, 'mensaje': 'Falla interna'};
    ir(t, '/comercio/bolsas/o1');
    await t.pumpAndSettle();
    expect(find.text('Falla interna'), findsOneWidget);
    api.fallo = null;
    await pulsar(t, find.text('Reintentar'));
    expect(find.text('Bolsa de pan'), findsOneWidget);
  });

  testWidgets('un h1 y botones de 44 px en la lista', (t) async {
    await abrirComercio(
      t,
      '/comercio/bolsas',
      ancho: 390,
      preparar: (a) => a.publicadas['o1'] = deHoy(publicacionJson('o1')),
    );
    final h1 = t.getSemantics(find.text('Bolsas').last);
    expect(h1.getSemanticsData().headingLevel, 1);
    for (final etiqueta in [
      'Crear una bolsa',
      'Ver detalle',
      'Crear una similar',
      'Despublicar',
      'Validar retiro',
    ]) {
      final boton = find
          .ancestor(
            of: find.text(etiqueta).first,
            matching: find.byType(TextButton),
          )
          .first;
      expect(
        t.getSize(boton).height,
        greaterThanOrEqualTo(44),
        reason: etiqueta,
      );
    }
  });
}
