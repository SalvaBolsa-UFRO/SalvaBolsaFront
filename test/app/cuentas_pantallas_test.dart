import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm13_resumen_local_test.dart' show elegir;

Future<ApiFalsa> abrir(
  WidgetTester t,
  String ruta, {
  String? rol,
  double ancho = 1280,
}) async {
  t.view.physicalSize = Size(ancho, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final api = ApiFalsa();
  guardarAcceso(rol == null ? null : tokenPrueba(rol, 600));
  await t.pumpWidget(
    Aplicacion(key: UniqueKey(), inicial: ruta, transporte: api.cliente),
  );
  await t.pumpAndSettle();
  return api;
}

Uri direccion(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).first))
        .routerDelegate
        .currentConfiguration
        .uri;

Future<void> pulsar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder campo(int i) => find.byType(TextField).at(i);

Future<void> elegirComuna(WidgetTester t, String comuna) async {
  await pulsar(t, find.byType(DropdownButtonFormField<String>).first);
  await t.tap(find.text(comuna).last);
  await t.pumpAndSettle();
}

Map<String, dynamic> ultimoCuerpo(ApiFalsa api, String ruta) =>
    jsonDecode(api.pedidos.lastWhere((r) => r.url.path.endsWith(ruta)).body);

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('Entrar enlaza a crear cuenta, comercio y recuperar', (t) async {
    await abrir(t, '/entrar');
    await pulsar(t, find.text('Crear cuenta'));
    expect(direccion(t).path, '/registro/vecino');
    expect(find.text('Crear cuenta de vecino'), findsWidgets);
    await pulsar(t, find.text('¿Ya tienes cuenta? Entrar'));
    await pulsar(t, find.text('Registrar mi comercio').first);
    expect(direccion(t).path, '/registro/comercio');
    await pulsar(t, find.text('¿Ya tienes cuenta? Entrar'));
    await pulsar(t, find.text('¿Olvidaste tu contraseña?'));
    expect(direccion(t).path, '/recuperar-password');
  });

  testWidgets('con sesión abierta el registro lleva a su página', (t) async {
    await abrir(t, '/registro/vecino', rol: 'VECINO');
    expect(direccion(t).path, '/vecino/descubrir');
  });

  testWidgets('registro de vecino: errores, correo repetido y envío', (
    t,
  ) async {
    final api = await abrir(t, '/registro/vecino', ancho: 390);
    await pulsar(t, find.text('Crear cuenta').last);
    expect(find.text('Escribe tu nombre.'), findsOneWidget);
    expect(find.text('Elige tu comuna.'), findsOneWidget);
    expect(
      find.textContaining('debes aceptar los términos de uso'),
      findsOneWidget,
    );
    expect(api.contar('POST', '/auth/registro/vecino'), 0);

    await t.enterText(campo(0), 'Camila Rojas');
    await t.enterText(campo(1), 'usado@correo.cl');
    await t.enterText(campo(2), '9 8765 4321');
    await t.enterText(campo(3), 'Rescate2026');
    await elegirComuna(t, 'Temuco');
    // La casilla, no su texto: los nombres del texto son enlaces.
    await pulsar(t, find.byType(Checkbox));
    await pulsar(t, find.text('Crear cuenta').last);
    // RF-01 A1 y A2: el error va junto al campo y se conservan los datos.
    expect(find.text('El correo ya está registrado.'), findsOneWidget);
    expect(t.widget<TextField>(campo(0)).controller!.text, 'Camila Rojas');
    expect(t.widget<TextField>(campo(3)).controller!.text, 'Rescate2026');

    await t.enterText(campo(1), 'camila@correo.cl');
    await pulsar(t, find.text('Crear cuenta').last);
    expect(find.text('Revisa tu correo'), findsOneWidget);
    expect(ultimoCuerpo(api, '/auth/registro/vecino'), {
      'nombre': 'Camila Rojas',
      'email': 'camila@correo.cl',
      'telefono': '+56987654321',
      'password': 'Rescate2026',
      'comuna': 'TEMUCO',
      'aceptaTerminos': true,
    });

    // Pedir otro enlace lleva el correo ya escrito.
    await pulsar(t, find.text('¿No te llegó? Pide otro enlace'));
    expect(direccion(t).path, '/verificar-correo');
    expect(t.widget<TextField>(campo(0)).controller!.text, 'camila@correo.cl');
    await pulsar(t, find.text('Enviar otro enlace'));
    expect(find.textContaining(ApiFalsa.generico), findsOneWidget);
  });

  testWidgets('registro de comercio: RUT, servidor y alta', (t) async {
    final api = await abrir(t, '/registro/comercio', ancho: 390);
    const datos = [
      'Manuel Huenchullán',
      'local@correo.cl',
      '9 1234 5678',
      'Aromos2026',
      '76543210-9',
      '4012587',
      'Panadería Los Aromos',
      'Av. Alemania 0845',
      '9 9123 4567',
    ];
    for (final (i, texto) in datos.indexed) {
      await t.enterText(campo(i), texto);
    }
    final hasta = find.text('Horario habitual de retiro: hasta');
    expect(hasta, findsNothing);
    await elegir(t, 1, '21:00');
    expect(hasta, findsNothing);
    await elegir(t, 2, '19:00');
    expect(hasta, findsOneWidget);
    await elegir(t, 3, '20:15');
    await elegirComuna(t, 'Temuco');
    // La casilla, no su texto: los nombres del texto son enlaces.
    await pulsar(t, find.byType(Checkbox));
    final registrar = find.widgetWithText(TextButton, 'Registrar mi comercio');
    await pulsar(t, registrar);
    expect(find.text('RUT inválido.'), findsOneWidget);
    expect(api.contar('POST', '/auth/registro/comercio'), 0);

    // RUT válido pero ya registrado (RF-02 A2).
    await t.enterText(campo(4), '76.543.210-3');
    await pulsar(t, registrar);
    expect(find.text('Este RUT ya tiene una cuenta.'), findsOneWidget);

    // Dirección que no se encuentra (RF-02 A5).
    await t.enterText(campo(4), '10000013-k');
    await t.enterText(campo(7), 'Calle Inexistente 0000');
    await pulsar(t, registrar);
    expect(
      find.text(
        'No pudimos ubicar la dirección. Corrígela e inténtalo de nuevo.',
      ),
      findsOneWidget,
    );

    await t.enterText(campo(7), 'Av. Alemania 0845');
    await pulsar(t, registrar);
    expect(find.text('Revisa tu correo'), findsOneWidget);
    expect(find.textContaining('local@correo.cl'), findsOneWidget);
    await pulsar(t, find.text('¿No te llegó? Pide otro enlace'));
    expect(direccion(t).path, '/verificar-correo');
    expect(direccion(t).queryParameters['correo'], 'local@correo.cl');
    final cuerpo = ultimoCuerpo(api, '/auth/registro/comercio');
    expect(cuerpo['rutComercial'], '10000013-K');
    expect(cuerpo['local']['horaCierre'], '21:00');
    expect(cuerpo['local']['horarioHabitualRetiro'], {
      'inicio': '19:00',
      'fin': '20:15',
    });
  });

  testWidgets('confirmar correo con el enlace y luego entrar', (t) async {
    final api = ApiFalsa()..enlaces['vrf_bueno_1234567890'] = 'VIGENTE';
    t.view.physicalSize = const Size(1280, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      Aplicacion(
        inicial: '/verificar-correo?token=vrf_bueno_1234567890',
        transporte: api.cliente,
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tu correo quedó confirmado'), findsOneWidget);
    expect(api.contar('POST', '/auth/verificacion-email/confirmar'), 1);
    await pulsar(t, find.widgetWithText(TextButton, 'Entrar').last);
    expect(direccion(t).path, '/entrar');
  });

  testWidgets('enlace usado, vencido o desconocido ofrece otro', (t) async {
    await abrir(t, '/verificar-correo?token=vrf_desconocido_123456');
    expect(find.text('Este enlace no es válido'), findsOneWidget);
    expect(find.text('Enviar otro enlace'), findsOneWidget);

    await abrir(t, '/verificar-correo');
    expect(find.text('Pide otro enlace de confirmación'), findsOneWidget);
    await pulsar(t, find.text('Enviar otro enlace'));
    expect(find.text('Escribe tu correo.'), findsOneWidget);
  });

  testWidgets('recuperar contraseña: mismo mensaje para cualquier correo', (
    t,
  ) async {
    final api = await abrir(t, '/recuperar-password');
    await t.enterText(campo(0), 'nadie@correo.cl');
    await pulsar(t, find.text('Enviar enlace'));
    expect(find.text('${ApiFalsa.generico}.'), findsOneWidget);
    expect(ultimoCuerpo(api, '/auth/password/recuperacion'), {
      'email': 'nadie@correo.cl',
    });
  });

  testWidgets('restablecer: regla, enlace vencido y cambio', (t) async {
    final api = ApiFalsa()
      ..enlaces['rst_bueno_1234567890'] = 'VIGENTE'
      ..enlaces['rst_viejo_1234567890'] = 'VENCIDO';
    t.view.physicalSize = const Size(1280, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      Aplicacion(
        inicial: '/restablecer-password?token=rst_viejo_1234567890',
        transporte: api.cliente,
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(campo(0), 'NuevaClave2026');
    await pulsar(t, find.text('Guardar contraseña'));
    expect(find.text('El enlace expiró'), findsOneWidget);
    await pulsar(t, find.text('Pedir otro enlace'));
    expect(direccion(t).path, '/recuperar-password');

    GoRouter.of(t.element(find.byType(Scaffold).first))
        .go('/restablecer-password?token=rst_bueno_1234567890');
    await t.pumpAndSettle();
    await t.enterText(campo(0), 'corta');
    await pulsar(t, find.text('Guardar contraseña'));
    expect(find.text('Usa al menos 8 caracteres.'), findsOneWidget);
    expect(api.contar('POST', '/auth/password/restablecer'), 1);
    await t.enterText(campo(0), 'NuevaClave2026');
    await pulsar(t, find.text('Guardar contraseña'));
    expect(find.text('Tu contraseña cambió'), findsOneWidget);
    expect(ultimoCuerpo(api, '/auth/password/restablecer'), {
      'token': 'rst_bueno_1234567890',
      'nuevaPassword': 'NuevaClave2026',
    });
  });

  testWidgets('ayuda pública con los dos recorridos', (t) async {
    await abrir(t, '/ayuda');
    expect(find.text('Soy vecino · Buscar una bolsa'), findsNWidgets(2));
    expect(find.text('¿Puedo cancelar una compra?'), findsOneWidget);
    await pulsar(t, find.text('Soy comercio · Gestionar bolsas'));
    expect(direccion(t).queryParameters['recorrido'], 'comercio');
    expect(find.text('¿Cuándo puedo retirar mis fondos?'), findsOneWidget);
  });

  testWidgets('con sesión de comercio la ayuda abre su recorrido', (t) async {
    await abrir(t, '/ayuda', rol: 'COMERCIANTE');
    expect(find.text('¿Cuándo puedo retirar mis fondos?'), findsOneWidget);
    await abrir(t, '/comercio/ayuda', rol: 'COMERCIANTE');
    expect(find.text('Soy vecino · Buscar una bolsa'), findsNothing);
    expect(find.text('¿Qué hago si no puedo leer el QR?'), findsOneWidget);
  });
}
