import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/rutas.dart';
import 'package:salvabolsa/screens/publico/terminos.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import 'cuentas_pantallas_test.dart'
    show abrir, campo, direccion, elegirComuna, pulsar;

const casilla = 'Acepto los términos de uso y la política de privacidad.';

bool marcada(WidgetTester t) =>
    t.widget<Checkbox>(find.byType(Checkbox)).value!;

Future<void> pulsarEnlace(WidgetTester t, String texto) async {
  await t.ensureVisible(find.text(casilla));
  await t.pumpAndSettle();
  await t.tapOnText(find.textRange.ofSubstring(texto));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('la página de términos es pública y cubre RNF-39', (t) async {
    await abrir(t, rutaTerminos);
    expect(direccion(t).path, rutaTerminos);
    expect(find.text('Términos de uso y privacidad'), findsWidgets);
    expect(find.textContaining('Versión $versionTerminos'), findsOneWidget);
    // Qué datos se guardan, para qué, cuánto tiempo y cómo eliminar la
    // cuenta, según la Ley N.º 19.628.
    for (final titulo in [
      '3. Qué datos guardamos',
      '4. Para qué los usamos',
      '5. Cuánto tiempo los guardamos',
      '6. Tus derechos',
      '7. Cómo eliminar tu cuenta',
    ]) {
      expect(find.text(titulo), findsOneWidget);
    }
    final texto = apartadosTerminos.expand((a) => a.$2).join(' ').toLowerCase();
    for (final dato in [
      'correo',
      'nombre',
      'celular',
      'comuna',
      'ubicación aproximada',
      '19.628',
      'acceso',
      'rectificarlos',
      'suprimirlos',
      'oponerte',
      'portable',
      'bloqueo',
      'eliminar mi cuenta',
      correoPrivacidad,
    ]) {
      expect(texto, contains(dato));
    }
  });

  testWidgets('con sesión abierta los términos se siguen viendo', (t) async {
    await abrir(t, rutaTerminos, rol: 'VECINO');
    expect(direccion(t).path, rutaTerminos);
    expect(find.text('7. Cómo eliminar tu cuenta'), findsOneWidget);
  });

  testWidgets('el pie de página enlaza a los términos', (t) async {
    await abrir(t, '/ayuda');
    await pulsar(t, find.text('Términos y privacidad'));
    expect(direccion(t).path, rutaTerminos);
  });

  group('enlaces de la casilla', () {
    late List<String> abiertas;
    setUp(() {
      abiertas = [];
      abrirTerminos = (context) async => abiertas.add(rutaTerminos);
    });
    tearDown(() => abrirTerminos = mostrarTerminos);

    for (final registro in ['/registro/vecino', '/registro/comercio']) {
      testWidgets('$registro: abren los términos sin dejar el formulario', (
        t,
      ) async {
        await abrir(t, registro);
        await t.enterText(campo(0), 'Camila Rojas');

        await pulsarEnlace(t, 'términos de uso');
        await pulsarEnlace(t, 'política de privacidad');

        expect(abiertas, [rutaTerminos, rutaTerminos]);
        // El enlace no marca la casilla ni cambia de página.
        expect(marcada(t), isFalse);
        expect(direccion(t).path, registro);
        expect(t.widget<TextField>(campo(0)).controller!.text, 'Camila Rojas');

        // La casilla se sigue marcando al pulsarla.
        await pulsar(t, find.byType(Checkbox));
        expect(marcada(t), isTrue);
      });
    }
  });

  testWidgets('fuera de la web se abren encima y se cierran sin perder datos', (
    t,
  ) async {
    await abrir(t, '/registro/vecino', ancho: 390);
    await t.enterText(campo(0), 'Camila Rojas');
    await elegirComuna(t, 'Padre Las Casas');

    await pulsarEnlace(t, 'política de privacidad');
    expect(find.text('3. Qué datos guardamos'), findsOneWidget);

    await pulsar(t, find.byTooltip('Cerrar'));
    expect(find.text('3. Qué datos guardamos'), findsNothing);
    expect(direccion(t).path, '/registro/vecino');
    expect(t.widget<TextField>(campo(0)).controller!.text, 'Camila Rojas');
    expect(find.text('Padre Las Casas'), findsOneWidget);
    expect(marcada(t), isFalse);
  });

  testWidgets('la casilla anuncia su texto y los enlaces van aparte', (
    t,
  ) async {
    final semantica = t.ensureSemantics();
    await abrir(t, '/registro/vecino');
    expect(find.bySemanticsLabel(casilla), findsWidgets);
    // Cada enlace es un nodo propio, marcado como enlace y con su acción.
    for (final nombre in ['términos de uso', 'política de privacidad']) {
      final nodo = find.semantics.byLabel(nombre).evaluate().single;
      final datos = nodo.getSemanticsData();
      expect(datos.flagsCollection.isLink, isTrue);
      expect(datos.hasAction(SemanticsAction.tap), isTrue);
    }
    semantica.dispose();
  });
}
