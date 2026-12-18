import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../sesion_cliente_test.dart' show tokenPrueba;

void main() {
  setUp(() => guardarAcceso(null));
  testWidgets('permite saltar el menú con el teclado', (tester) async {
    await tester.pumpWidget(
      Aplicacion(transporte: MockClient((_) async => http.Response('{}', 200))),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Contenido principal',
    );
  });
  for (final caso in [
    ('/', null, 'Comida buena, a mitad de precio o menos.'),
    ('/vecino/descubrir/123', null, 'Detalle de la bolsa'),
    (
      '/vecino/perfil',
      null,
      'Necesitas entrar con tu cuenta para ver esa página.',
    ),
    ('/comercio/saldo', 'VECINO', 'Es para otro tipo de cuenta.'),
    (
      '/comercio/productos/nuevo',
      'COMERCIANTE',
      'Guardarlo no publica bolsas. Todos los campos son obligatorios.',
    ),
    ('/inventada', null, 'No encontramos esta página'),
  ]) {
    testWidgets('abre ${caso.$1} como ${caso.$2 ?? "visitante"}', (
      tester,
    ) async {
      if (caso.$2 != null) guardarAcceso(tokenPrueba(caso.$2!, 300));
      await tester.pumpWidget(
        Aplicacion(
          inicial: caso.$1,
          transporte: MockClient((_) async => http.Response('{}', 200)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(caso.$3), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
