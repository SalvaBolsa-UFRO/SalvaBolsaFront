import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/screens/publico/ilustracion_bolsa.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import 'vencimiento_test.dart' show abrir;

double _avance(WidgetTester t) {
  final dibujo = t.widget<CustomPaint>(
    find.descendant(
      of: find.byType(IlustracionBolsa),
      matching: find.byType(CustomPaint),
    ),
  );
  return (dibujo.painter! as dynamic).tiempo.value as double;
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('cambiar de página no anima: la nueva aparece de inmediato', (
    t,
  ) async {
    await abrir(t, '/');
    GoRouter.of(t.element(find.byType(Scaffold).first)).go('/ayuda');
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(find.byType(IlustracionBolsa), findsNothing);
    expect(find.byType(Scaffold), findsOneWidget);
  });

  testWidgets('la bolsa de la portada se anima y termina en su lugar', (
    t,
  ) async {
    await abrir(t, '/');
    expect(_avance(t), 1);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: IlustracionBolsa())),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(_avance(t), inExclusiveRange(0, 1));
    await t.pumpAndSettle();
    expect(_avance(t), 1);
  });

  testWidgets('sin animación si el sistema pide reducir el movimiento', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: const Scaffold(body: IlustracionBolsa()),
          ),
        ),
      ),
    );
    await t.pump();
    expect(_avance(t), 1);
  });
}
