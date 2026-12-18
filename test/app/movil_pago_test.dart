import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/services/pasarela/memoria.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import 'm11_compra_test.dart' show conCarrito, alternarAceptacion, ruta;
import 'm4_pantallas_test.dart' show abrir, pulsar;

const pagina = '/vecino/carrito/k1/pago';

Future<void> pagar(WidgetTester t) async {
  await alternarAceptacion(t);
  await pulsar(t, find.text(r'Pagar $6.490'));
}

Future<void> salirYVolver(WidgetTester t) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await t.pump();
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    guardarAcceso(null);
    salidas.clear();
  });
  tearDown(() {
    Plataforma.movil = false;
    origen = () => 'http://localhost';
    abrirPasarela = (url) async {
      salidas.add(url);
      return true;
    };
  });

  testWidgets('en el teléfono vuelve a la app con el esquema salvabolsa', (
    t,
  ) async {
    Plataforma.movil = true;
    origen = () => 'salvabolsa://app';
    final api = await abrir(t, pagina, 'VECINO', api: conCarrito());
    await pagar(t);
    final cuerpo = jsonDecode(
      api.pedidos.lastWhere((r) => r.url.path.endsWith('/k1/pago')).body,
    );
    expect(
      cuerpo['urlRetorno'],
      'salvabolsa://app/vecino/carrito/k1/resultado',
    );
    expect(salidas, ['https://pasarela.example/checkout/ps_k1']);
  });

  testWidgets('al volver de la pasarela muestra el resultado', (t) async {
    Plataforma.movil = true;
    await abrir(t, pagina, 'VECINO', api: conCarrito());
    await pagar(t);
    await salirYVolver(t);
    expect(ruta(t), '/vecino/carrito/k1/resultado');
  });

  testWidgets('en la web no navega al volver al primer plano', (t) async {
    await abrir(t, pagina, 'VECINO', api: conCarrito());
    await pagar(t);
    await salirYVolver(t);
    expect(ruta(t), pagina);
  });

  testWidgets('avisa si el teléfono no puede abrir la pasarela', (t) async {
    Plataforma.movil = true;
    abrirPasarela = (_) async => false;
    await abrir(t, pagina, 'VECINO', api: conCarrito());
    await pagar(t);
    expect(find.textContaining('No se pudo abrir la pasarela'), findsOneWidget);
    expect(find.text('Abriendo la pasarela…'), findsNothing);
    expect(find.text(r'Pagar $6.490'), findsOneWidget);
    expect(ruta(t), pagina);
  });

  testWidgets('bajar la cortina de notificaciones no lleva al resultado', (
    t,
  ) async {
    Plataforma.movil = true;
    await abrir(t, pagina, 'VECINO', api: conCarrito());
    await pagar(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(ruta(t), pagina);
    await salirYVolver(t);
    expect(ruta(t), '/vecino/carrito/k1/resultado');
  });
}
