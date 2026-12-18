// Reglas de navegación y carga que probaba la web anterior (Vue), M7.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm4_pantallas_test.dart' show abrir, ir, pulsar;

const deVecino = [
  '/vecino/rescates',
  '/vecino/rescates/1/credencial',
  '/vecino/perfil',
];
const deComercio = [
  '/comercio/resumen',
  '/comercio/productos',
  '/comercio/bolsas',
  '/comercio/bolsas/1/similar',
  '/comercio/saldo',
  '/comercio/local',
  '/comercio/validar',
  '/comercio/ayuda',
];

Uri direccion(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).first))
        .routerDelegate
        .currentConfiguration
        .uri;

Future<Uri> visitar(WidgetTester t, String ruta) async {
  ir(t, ruta);
  await t.pumpAndSettle();
  return direccion(t);
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('sin sesión, las páginas privadas piden entrar y la recuerdan', (
    t,
  ) async {
    await t.pumpWidget(Aplicacion(transporte: ApiFalsa().cliente));
    await t.pumpAndSettle();
    for (final ruta in [...deVecino, ...deComercio]) {
      final uri = await visitar(t, ruta);
      expect(uri.path, '/entrar', reason: ruta);
      expect(uri.queryParameters['volver'], ruta);
    }
    for (final ruta in [
      '/',
      '/entrar',
      '/ayuda',
      descubrirUno,
      descubrirRaiz,
    ]) {
      expect((await visitar(t, ruta)).path, ruta);
    }
  });

  for (final (rol, propias, ajenas, inicio) in [
    ('VECINO', deVecino, deComercio, '/vecino/descubrir'),
    ('COMERCIANTE', deComercio, deVecino, '/comercio/resumen'),
  ]) {
    testWidgets('$rol abre solo sus páginas y "entrar" lo lleva a su inicio', (
      t,
    ) async {
      await abrir(t, '/', rol);
      for (final ruta in propias) {
        expect((await visitar(t, ruta)).path, ruta);
      }
      for (final ruta in ajenas) {
        expect((await visitar(t, ruta)).path, '/sin-permiso', reason: ruta);
      }
      expect((await visitar(t, '/entrar')).path, inicio);
    });
  }

  for (final ruta in [
    '/no-existe',
    '/vecino/no-existe',
    '/vecino/ahorro',
    '/comercio/a/b',
  ]) {
    testWidgets('$ruta muestra la página no encontrada', (t) async {
      await t.pumpWidget(
        Aplicacion(inicial: ruta, transporte: ApiFalsa().cliente),
      );
      await t.pumpAndSettle();
      expect(find.text('No encontramos esta página'), findsOneWidget);
    });
  }

  testWidgets('tras salir, volver a una página privada pide entrar', (t) async {
    await abrir(t, '/vecino/perfil', 'VECINO');
    await pulsar(t, find.text('Salir'));
    expect(leerAcceso(), isNull);
    final uri = await visitar(t, '/vecino/perfil');
    expect(uri.path, '/entrar');
    expect(uri.queryParameters['volver'], '/vecino/perfil');
  });

  testWidgets('elegir un canal sin guardar no cambia el perfil', (t) async {
    await abrir(t, '/vecino/perfil/preferencias', 'VECINO');
    await pulsar(t, find.text('Mensaje de texto (SMS)'));
    expect(await visitar(t, '/vecino/perfil'), Uri.parse('/vecino/perfil'));
    expect(find.text('Mensaje de texto (SMS)'), findsNothing);
    expect(find.textContaining('Correo electrónico'), findsOneWidget);
  });

  testWidgets('una lista atrasada no reemplaza a la última pedida', (t) async {
    final respuestas = <String, Completer<http.Response>>{};
    guardarAcceso(tokenPrueba('COMERCIANTE', 600));
    await t.pumpWidget(
      Aplicacion(
        inicial: '/comercio/productos',
        transporte: MockClient((r) {
          final clave =
              r.url.queryParameters['incluirArchivadas'] ?? r.url.path;
          return (respuestas[clave] = Completer()).future;
        }),
      ),
    );
    await t.pumpAndSettle();
    await pulsar(t, find.text('Mostrar también los archivados'));
    respuestas['true']!.complete(lista('Nueva'));
    await t.pumpAndSettle();
    respuestas['false']!.complete(lista('Vieja'));
    await t.pumpAndSettle();
    expect(find.text('Nueva'), findsOneWidget);
    expect(find.text('Vieja'), findsNothing);
  });
}

const descubrirRaiz = '/vecino/descubrir', descubrirUno = '/vecino/descubrir/1';

http.Response lista(String nombre) => http.Response(
  jsonEncode([
    {
      'plantillaId': nombre,
      'nombre': nombre,
      'categoria': 'PANADERIA_PASTELERIA',
      'descripcionContenido': 'Marraquetas',
      'alergenos': ['GLUTEN'],
      'valorReferencia': 9500,
      'archivada': false,
      'creadaEn': '2026-12-04T17:05:00Z',
      'actualizadaEn': '2026-12-04T17:05:00Z',
    },
  ]),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
