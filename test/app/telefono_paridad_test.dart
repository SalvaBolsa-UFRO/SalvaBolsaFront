import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/app/historial.dart';
import 'package:salvabolsa/app/rutas.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_dinero.dart';
import '../apoyo/api_falsa.dart';
import '../m10_bolsas_reglas_test.dart' show publicacionJson;
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm10_bolsas_test.dart' show deHoy;
import 'm11_compra_test.dart' show conCarrito, ruta;
import 'm14_detalle_test.dart' show oferta;
import 'm4_pantallas_test.dart' show pulsar;
import 'm5_similar_test.dart' show mediodia, producto, similar;

String _direccion(String patron) {
  final id = switch (patron) {
    '/vecino/descubrir/:id' => 'p2',
    '/comercio/bolsas/:id' || '/comercio/bolsas/:id/similar' => 'o1',
    '/comercio/saldo/retiros/:id' => 'r1',
    _ when patron.startsWith('/vecino/') => 'k1',
    _ => 'p1',
  };
  return patron.replaceFirst(':id', id);
}

Future<void> _abrir(WidgetTester t, Size medida, String destino) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = medida;
  addTearDown(t.view.reset);
  final rol = rolNecesario(destino);
  guardarAcceso(rol == null ? null : tokenPrueba(rol, 600));
  final api = conCarrito()
    ..cercanas.add(oferta())
    ..rescates.add(pedidoFalso('k1', 'CONFIRMADA'))
    ..plantillas['p1'] = producto('p1', 'Bolsa de pan')
    ..publicadas['o1'] = deHoy(publicacionJson('o1'))
    ..similares['o1'] = similar('p1', '19:00', '20:15')
    ..horario = perfilLocalFalso();
  final dinero = ApiDinero()..retiros.add(retiroFalso('r1', 5000));
  final esDinero =
      destino.startsWith('/comercio/saldo') ||
      const {resumen, '/comercio/validar', '/comercio/local'}.contains(destino);
  await t.pumpWidget(
    Aplicacion(
      inicial: destino == descubrir ? '$destino?comuna=TEMUCO' : destino,
      transporte: esDinero ? dinero.cliente : api.cliente,
      reloj: mediodia,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    Plataforma.movil = true;
    historial.limpiar();
  });
  tearDown(() {
    Plataforma.movil = false;
    guardarAcceso(null);
  });

  for (final medida in [const Size(360, 800), const Size(412, 915)]) {
    for (final patron in paginas.keys) {
      final destino = _direccion(patron);
      testWidgets('${medida.width.toInt()} px · $patron', (t) async {
        await _abrir(t, medida, destino);
        expect(t.takeException(), isNull, reason: destino);
        expect(Uri.parse(ruta(t)).path, destino);
      });
    }
  }

  for (final destino in [
    '/registro/vecino',
    '/registro/comercio',
    '/entrar',
    '/comercio/local',
  ]) {
    testWidgets('el teclado deja visible el campo activo en $destino', (
      t,
    ) async {
      const medida = Size(360, 800);
      await _abrir(t, medida, destino);
      if (destino == '/comercio/local') {
        await pulsar(t, find.text('Editar datos'));
      }
      final campo = find.byType(TextField).last;
      await t.ensureVisible(campo);
      await t.showKeyboard(campo);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.enterText(campo, 'Prueba2026');
      await t.pumpAndSettle();

      expect(t.takeException(), isNull);
      expect(t.getRect(campo).bottom, lessThanOrEqualTo(medida.height - 300));
    });
  }
}
