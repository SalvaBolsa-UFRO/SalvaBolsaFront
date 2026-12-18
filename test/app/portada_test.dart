import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';

void main() {
  testWidgets('la portada separa el título, las secciones y sus pasos', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      Aplicacion(transporte: MockClient((_) async => http.Response('{}', 200))),
    );
    await t.pumpAndSettle();
    for (final (titulo, nivel) in [
      ('Comida buena, a mitad de precio o menos.', 1),
      ('Así funciona', 2),
      ('1. Elige una bolsa', 3),
      ('2. Resérvala y paga', 3),
      ('3. Retírala en el local', 3),
      ('Antes de comprar', 2),
      ('¿Tienes un comercio?', 2),
    ]) {
      final datos = t.getSemantics(find.text(titulo)).getSemanticsData();
      expect(datos.headingLevel, nivel);
      expect(datos.label, titulo);
    }
  });
}
