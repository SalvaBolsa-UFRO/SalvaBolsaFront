import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/historial.dart';
import 'package:salvabolsa/services/plataforma.dart';

import 'm10_publicar_test.dart' show abrirComercio, horarioLocal;
import 'marco_movil_test.dart' show abrirMovil;

void main() {
  setUp(historial.limpiar);

  testWidgets('Descubrir deja su título en la barra del teléfono', (t) async {
    await abrirMovil(t, '/vecino/descubrir?comuna=TEMUCO');
    expect(find.text('Descubrir'), findsOneWidget);
    expect(find.text('Descubre bolsas cerca de ti'), findsNothing);
  });

  testWidgets('Crear una bolsa muestra el paso como una frase', (t) async {
    Plataforma.movil = true;
    addTearDown(() => Plataforma.movil = false);
    await abrirComercio(
      t,
      '/comercio/bolsas/nueva',
      ancho: 360,
      preparar: (api) => api.horario = horarioLocal,
    );
    expect(find.text('Paso 1 de 2'), findsOneWidget);
  });

  testWidgets(
    'Validar retiro identifica el campo como código de seis dígitos',
    (t) async {
      await abrirMovil(t, '/comercio/validar', 'COMERCIANTE');
      final campo = t.widget<TextField>(find.byType(TextField));
      expect(campo.decoration?.hintText, '6 dígitos');
      expect(campo.controller?.text, isEmpty);
    },
  );
}
