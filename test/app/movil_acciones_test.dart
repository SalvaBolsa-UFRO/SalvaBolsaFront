import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/app/historial.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm11_compra_test.dart' show conCarrito, ruta;
import 'm14_detalle_test.dart' show conOferta, detalle;

Future<void> _abrir(WidgetTester t, String destino, ApiFalsa api) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(360, 800);
  addTearDown(t.view.reset);
  guardarAcceso(tokenPrueba('VECINO', 600));
  await t.pumpWidget(Aplicacion(inicial: destino, transporte: api.cliente));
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

  final acciones = {
    detalle: ('Agregar al carrito', conOferta),
    '/vecino/carrito': ('Ir a pagar', conCarrito),
    '/vecino/carrito/k1/pago': (r'Pagar $6.490', conCarrito),
  };
  for (final MapEntry(key: destino, value: (etiqueta, datos))
      in acciones.entries) {
    testWidgets('$etiqueta queda visible al desplazar $destino', (t) async {
      await _abrir(t, destino, datos());
      final boton = find.text(etiqueta);
      expect(boton.hitTestable(), findsOneWidget);
      final posicion = t.getCenter(boton);

      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -380));
      await t.pumpAndSettle();

      expect(boton.hitTestable(), findsOneWidget);
      expect(t.getCenter(boton), posicion);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('elegir el comercio evita pagar otro pedido', (t) async {
    final api = conCarrito()
      ..carrito.add(
        pedidoFalso(
          'k2',
          'RESERVADA',
          comercio: 'Frutas del centro',
          retencionExpiraEn: clock.now().add(const Duration(minutes: 9)),
        ),
      );
    await _abrir(t, '/vecino/carrito', api);
    await t.tap(find.text('Ir a pagar').hitTestable());
    await t.pumpAndSettle();

    final opcion = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Frutas del centro'),
    );
    await t.tap(opcion);
    await t.pumpAndSettle();
    expect(ruta(t), '/vecino/carrito/k2/pago');
  });
}
