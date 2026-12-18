import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import 'm12_dinero_test.dart' show abrir, boton;
import 'm4_pantallas_test.dart' show pulsar;

const validaciones = '/comercios/me/validaciones-retiro';

void main() {
  setUp(() => guardarAcceso(null));
  tearDown(() => Plataforma.escanearQr = null);

  testWidgets('sin cámara no aparece Escanear QR', (t) async {
    await abrir(t, '/comercio/validar');
    expect(boton('Escanear QR'), findsNothing);
    expect(boton('Verificar código'), findsOneWidget);
  });

  testWidgets('el QR escaneado se verifica', (t) async {
    Plataforma.escanearQr = (_) async => 'tok-qr-123';
    final api = await abrir(t, '/comercio/validar');
    await pulsar(t, boton('Escanear QR'));
    final cuerpo = jsonDecode(
      api.pedidos.lastWhere((r) => r.url.path.endsWith(validaciones)).body,
    );
    expect(cuerpo, {'metodo': 'QR', 'qrToken': 'tok-qr-123'});
    expect(find.text('Pedido P-20261204-0184'), findsOneWidget);
    expect(boton('Confirmar entrega'), findsOneWidget);
  });

  testWidgets('cancelar el escaneo no envía nada', (t) async {
    Plataforma.escanearQr = (_) async => null;
    final api = await abrir(t, '/comercio/validar');
    await pulsar(t, boton('Escanear QR'));
    expect(api.contar('POST', validaciones), 0);
    expect(boton('Verificar código'), findsOneWidget);
  });

  testWidgets('QR no reconocido: avisa y el código sigue disponible', (
    t,
  ) async {
    Plataforma.escanearQr = (_) async => 'otro';
    await abrir(t, '/comercio/validar');
    await pulsar(t, boton('Escanear QR'));
    expect(find.text('Pedido P-20261204-0184'), findsNothing);
    expect(boton('Verificar código'), findsOneWidget);
  });

  testWidgets('el menú dice Validar retiro cuando no hay cámara', (t) async {
    Plataforma.escanearQr = null;
    await abrir(t, '/comercio/saldo');
    expect(boton('Validar retiro'), findsOneWidget);
    expect(find.text('Validar QR'), findsNothing);
  });

  testWidgets('el menú dice Validar QR cuando hay cámara', (t) async {
    Plataforma.escanearQr = (_) async => null;
    await abrir(t, '/comercio/saldo');
    expect(boton('Validar QR'), findsOneWidget);
    expect(find.text('Validar retiro'), findsNothing);
  });
}
