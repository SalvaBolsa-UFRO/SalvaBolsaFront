import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../sesion_cliente_test.dart' show tokenPrueba;

Future<void> abrir(WidgetTester t, String ruta, {int perfil = 200}) async {
  await t.pumpWidget(
    Aplicacion(
      inicial: ruta,
      transporte: MockClient(
        (r) async =>
            http.Response('{}', r.url.path.endsWith('/me') ? perfil : 200),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Uri direccion(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold)))
        .routerDelegate
        .currentConfiguration
        .uri;
void main() {
  setUp(() => guardarAcceso(null));
  for (final ruta in ['/', '/ayuda', '/vecino/descubrir', '/vecino/perfil']) {
    for (final guardado in [true, false]) {
      testWidgets(
        'vencimiento ${guardado ? "guardado" : "durante la visita"} en $ruta',
        (t) async {
          guardarAcceso(tokenPrueba('VECINO', guardado ? -20 : 30));
          await abrir(t, ruta);
          if (!guardado) {
            await t.pump(const Duration(seconds: 32));
            await t.pumpAndSettle();
          }
          expect(leerAcceso(), isNull);
          final uri = direccion(t);
          if (ruta.endsWith('perfil')) {
            expect(uri.path, '/entrar');
            expect(uri.queryParameters['volver'], ruta);
          } else {
            expect(uri.path, ruta);
          }
        },
      );
    }
  }
  for (final ruta in ['/vecino/descubrir', '/vecino/perfil']) {
    testWidgets('401 en $ruta respeta la privacidad de la ruta', (t) async {
      guardarAcceso(tokenPrueba('VECINO', 300));
      await abrir(t, ruta, perfil: 401);
      expect(leerAcceso(), isNull);
      expect(direccion(t).path, ruta.endsWith('perfil') ? '/entrar' : ruta);
    });
  }
}
