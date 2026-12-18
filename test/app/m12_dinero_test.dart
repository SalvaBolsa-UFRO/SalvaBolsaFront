import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_dinero.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm4_pantallas_test.dart' show campo, pulsar;

Future<ApiDinero> abrir(
  WidgetTester t,
  String ruta, {
  ApiDinero? api,
  double ancho = 1280,
}) async {
  t.view.physicalSize = Size(ancho, 2200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final falsa = api ?? ApiDinero();
  guardarAcceso(tokenPrueba('COMERCIANTE', 600));
  await t.pumpWidget(Aplicacion(inicial: ruta, transporte: falsa.cliente));
  await t.pumpAndSettle();
  return falsa;
}

Finder boton(String texto) => find.widgetWithText(TextButton, texto);
bool activo(WidgetTester t, String texto) =>
    t.widget<TextButton>(boton(texto)).onPressed != null;
bool enfocado(int i) =>
    (campo(i).evaluate().single.widget as TextField).focusNode!.hasFocus;

Future<void> escribir(WidgetTester t, int i, String texto) async {
  await t.enterText(campo(i), texto);
  await t.pumpAndSettle();
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('validar: código bueno, confirmar una sola vez', (t) async {
    final api = await abrir(t, '/comercio/validar');
    expect(find.text('Validar retiro'), findsWidgets);
    await escribir(t, 0, '111111');
    await pulsar(t, boton('Verificar código'));
    expect(find.text('Pedido P-20261204-0184'), findsOneWidget);
    expect(find.text('Camila R.'), findsOneWidget);
    expect(find.text('Bolsa panadería del día · \$2.990'), findsOneWidget);
    expect(find.text('4 dic, 19:00–20:15 · límite 20:30'), findsOneWidget);
    // Doble clic: la segunda pulsación no envía otra confirmación.
    await t.ensureVisible(boton('Confirmar entrega'));
    await t.tap(boton('Confirmar entrega'));
    await t.tap(boton('Confirmar entrega'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(
      api.contar('POST', '/comercios/me/validaciones-retiro/val-1/confirmar'),
      1,
    );
    expect(api.efectosEntrega, 1);
    expect(find.text('Bolsa entregada'), findsOneWidget);
    expect(find.textContaining('Se liberaron \$2.990'), findsOneWidget);
    expect(find.text('\$10.423'), findsOneWidget);
    await pulsar(t, boton('Validar otro retiro'));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('validar: reintento sin conexión no libera dos veces', (t) async {
    final api = await abrir(t, '/comercio/validar');
    await escribir(t, 0, '111111');
    await pulsar(t, boton('Verificar código'));
    api.cortarRespuesta = true;
    await pulsar(t, boton('Confirmar entrega'));
    expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
    await pulsar(t, boton('Confirmar entrega'));
    expect(find.text('Bolsa entregada'), findsOneWidget);
    final claves = {
      for (final r in api.pedidos)
        if (r.url.path.endsWith('/confirmar')) r.headers['X-Idempotency-Key'],
    };
    expect(claves, hasLength(1));
    expect(api.efectosEntrega, 1);
  });

  testWidgets('validar: rechazos junto al campo y foco en él', (t) async {
    final api = await abrir(t, '/comercio/validar', ancho: 390);
    await pulsar(t, boton('Verificar código'));
    expect(
      find.text('Escribe los 6 dígitos del código de respaldo.'),
      findsOneWidget,
    );
    expect(enfocado(0), isTrue);
    expect(api.contar('POST', '/comercios/me/validaciones-retiro'), 0);
    for (final (codigo, texto) in [
      ('999999', 'Te quedan 9 intentos antes del bloqueo.'),
      ('222222', 'Este pedido no corresponde a tu local.'),
      (
        '333333',
        'Credencial vencida; pide al vecino actualizarla con conexión.',
      ),
      ('444444', 'Este pedido ya fue retirado el 4 dic a las 19:31.'),
      ('555555', 'El retiro comienza a las 19:00.'),
    ]) {
      await escribir(t, 0, codigo);
      await pulsar(t, boton('Verificar código'));
      expect(find.textContaining(texto), findsOneWidget, reason: codigo);
      expect(enfocado(0), isTrue);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('saldo: cifras, retiro confirmado una vez e historial', (
    t,
  ) async {
    final api = await abrir(t, '/comercio/saldo');
    expect(find.text('\$7.433'), findsOneWidget);
    expect(find.text('\$2.990'), findsOneWidget);
    expect(find.text('\$18.750'), findsOneWidget);
    expect(find.textContaining('Aún no has retirado fondos'), findsOneWidget);
    await pulsar(t, boton('Retirar fondos'));
    expect(find.text('Panadería Los Aromos SpA'), findsOneWidget);
    expect(
      find.text('Banco del Estado de Chile · Cuenta corriente ****4821'),
      findsOneWidget,
    );
    await t.tap(boton('Confirmar retiro'));
    await t.tap(boton('Confirmar retiro'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(api.contar('POST', '/comercios/me/finanzas/retiros-fondos'), 1);
    expect(api.retiros, hasLength(1));
    expect(find.textContaining('Pediste retirar \$7.433'), findsOneWidget);
    expect(find.text('En transferencia'), findsWidgets);
    expect(
      find.text('Ya tienes un retiro de fondos en curso.'),
      findsOneWidget,
    );
    expect(activo(t, 'Retirar fondos'), isFalse);
    await pulsar(t, find.text('Ver detalle'));
    expect(find.text('Retiro de fondos'), findsWidgets);
    expect(
      find.textContaining('Intento 1 · 4 dic 2026, 21:10'),
      findsOneWidget,
    );
  });

  testWidgets('saldo: bajo el umbral y sin cuenta, la acción no se ofrece', (
    t,
  ) async {
    final api = ApiDinero()
      ..saldo!['disponible'] = 4999
      ..saldo!['retiroHabilitado'] = false;
    await abrir(t, '/comercio/saldo', api: api, ancho: 390);
    expect(activo(t, 'Retirar fondos'), isFalse);
    expect(find.textContaining('al menos \$5.000'), findsWidgets);
    api.saldo!
      ..['disponible'] = 9000
      ..remove('cuentaAbono');
    await t.pump(const Duration(seconds: 31));
    await t.pumpAndSettle();
    expect(find.text('\$9.000'), findsOneWidget);
    await pulsar(t, boton('Ir a Perfil del local'));
    expect(find.text('Registrar cuenta de abono'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('saldo sin la ruta del backend: igual se puede pedir', (t) async {
    final api = ApiDinero()..saldo = null;
    await abrir(t, '/comercio/saldo', api: api);
    expect(
      find.text('No pudimos mostrar tu saldo en este momento.'),
      findsOneWidget,
    );
    await pulsar(t, boton('Retirar fondos'));
    expect(find.text('Todo tu saldo disponible'), findsOneWidget);
    await pulsar(t, boton('Confirmar retiro'));
    expect(api.retiros, hasLength(1));
    // Un segundo pedido choca con el que está en curso (409).
    await pulsar(t, boton('Retirar fondos'));
    await pulsar(t, boton('Confirmar retiro'));
    expect(find.text('Ya tienes un retiro de fondos en curso'), findsOneWidget);
    expect(api.retiros, hasLength(1));
  });

  testWidgets('perfil del local: registra, enmascara y rechaza cambios', (
    t,
  ) async {
    final api = ApiDinero()..saldo!.remove('cuentaAbono');
    await abrir(t, '/comercio/local', api: api);
    expect(find.text('Registrar cuenta de abono'), findsOneWidget);
    await pulsar(t, boton('Guardar cuenta'));
    expect(find.text('Escribe el nombre del titular.'), findsOneWidget);
    expect(enfocado(0), isTrue);
    expect(api.contar('PUT', '/comercios/me/cuenta-abono'), 0);
    await escribir(t, 0, 'Panadería Los Aromos SpA');
    await escribir(t, 1, '76.543.210-3');
    await escribir(t, 2, 'Banco del Estado de Chile');
    await pulsar(t, find.byType(DropdownButtonFormField<String>));
    await pulsar(t, find.text('Cuenta vista').last);
    await escribir(t, 3, '00012344821');
    await pulsar(t, boton('Guardar cuenta'));
    expect(find.text('Cuenta de abono guardada.'), findsOneWidget);
    expect(find.text('Cuenta vista ****4821'), findsOneWidget);
    expect(find.textContaining('00012344821'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    // Cambiar con pedidos pendientes: 409 con el motivo.
    api.pendientesDeRetiro = true;
    await pulsar(t, boton('Cambiar cuenta'));
    await escribir(t, 0, 'Otro titular');
    await escribir(t, 1, '12345678-5');
    await escribir(t, 2, 'Banco de Chile');
    await pulsar(t, find.byType(DropdownButtonFormField<String>));
    await pulsar(t, find.text('Cuenta corriente').last);
    await escribir(t, 3, '99887766');
    await pulsar(t, boton('Guardar cuenta'));
    expect(find.textContaining('pedidos pendientes de retiro'), findsWidgets);
    // RUT rechazado por el servidor (422): error junto al campo.
    api.pendientesDeRetiro = false;
    await escribir(t, 1, '11111111-1');
    await pulsar(t, boton('Guardar cuenta'));
    expect(find.text('El RUT del titular no es válido'), findsOneWidget);
    expect(enfocado(1), isTrue);
    await pulsar(t, boton('Cancelar'));
    expect(find.text('Cuenta vista ****4821'), findsOneWidget);
  });
}
