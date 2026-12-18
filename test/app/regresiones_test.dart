import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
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

void main() {
  setUp(() => guardarAcceso(null));
  testWidgets('cada control visible ofrece 44 píxeles por lado en escritorio', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await abrir(t, '/');
      for (final label in [
        'SalvaBolsa',
        'Entrar',
        'Para vecinos',
        'Descubrir bolsas',
      ]) {
        final control = find
            .ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            )
            .first;
        final size = t.getSize(
          find.descendant(of: control, matching: find.byType(Material)).first,
        );
        expect(size.height, greaterThanOrEqualTo(44), reason: label);
        expect(size.width, greaterThanOrEqualTo(44));
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
  testWidgets('Productos activo se pinta verde con texto blanco', (t) async {
    guardarAcceso(tokenPrueba('COMERCIANTE', 300));
    await abrir(t, '/comercio/productos/nuevo');
    final el = t.element(find.text('Productos'));
    expect(DefaultTextStyle.of(el).style.color, Colors.white);
    expect(
      find.ancestor(
        of: find.text('Productos'),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.color == const Color(0xff012d1d),
        ),
      ),
      findsWidgets,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Descubre conserva el borde activo al ver una bolsa', (t) async {
    await abrir(t, '/vecino/descubrir/ejemplo');
    final cajas = t.widgetList<DecoratedBox>(
      find.ancestor(
        of: find.text('Descubre'),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      cajas.any((caja) {
        final estilo = caja.decoration;
        return estilo is BoxDecoration &&
            estilo.border?.bottom.color == const Color(0xffffb74d);
      }),
      isTrue,
    );
  });
  testWidgets('el título de una página es un h1 independiente', (t) async {
    await abrir(t, '/ayuda');
    final node = t.getSemantics(find.text('Ayuda').first);
    expect(node.getSemanticsData().headingLevel, 1);
    expect(node.getSemanticsData().label, 'Ayuda');
  });
  testWidgets('al navegar el foco pasa al contenido', (t) async {
    await abrir(t, '/');
    await t.tap(find.text('Para vecinos'));
    await t.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Contenido principal',
    );
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets('la barra de 360 conserva palabras enteras a escala $scale', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 800);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await abrir(t, '/vecino/descubrir');
      for (final label in ['Descubre', 'Mis rescates', 'Perfil']) {
        final p = t.renderObject<RenderParagraph>(find.text(label));
        int start = 0;
        for (final palabra in label.split(' ')) {
          final boxes = p.getBoxesForSelection(
            TextSelection(
              baseOffset: start,
              extentOffset: start + palabra.length,
            ),
          );
          expect(
            boxes.map((box) => box.top).toSet(),
            hasLength(1),
            reason: palabra,
          );
          start += palabra.length + 1;
        }
      }
    });
  }
}
