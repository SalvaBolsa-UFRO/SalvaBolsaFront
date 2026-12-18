import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/screens/publico/entrar.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

/// Acceso con iat y exp, como los que emite el backend.
String acceso(String rol, int segundos, {int n = 0}) {
  final ahora = clock.now().millisecondsSinceEpoch ~/ 1000;
  final datos = base64Url.encode(
    utf8.encode(
      jsonEncode({'rol': rol, 'iat': ahora, 'exp': ahora + segundos, 'n': n}),
    ),
  );
  return 'cabecera.$datos.firma';
}

http.Response json(Object cuerpo, [int estado = 200]) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() => guardarAcceso(null));

  test('revisa el formulario antes de enviarlo', () {
    expect(revisarEntrada('', '').keys, ['email', 'password']);
    expect(revisarEntrada('nombre', 'x').keys, ['email']);
    expect(revisarEntrada(' ana@correo.cl ', 'clave'), isEmpty);
  });

  test('guarda el código de renovación y lo recupera al recargar', () {
    final sesion = Sesion();
    sesion.entrar(acceso('VECINO', 1800), renovacion: 'rft_1');
    final otra = Sesion();
    expect(otra.rol, 'VECINO');
    expect(otra.renovacion, 'rft_1');
    otra.dispose();
    sesion.dispose();
  });

  test('con actividad renueva antes de vencer y sigue abierta', () {
    fakeAsync((async) {
      var renovaciones = 0;
      final sesion = Sesion();
      sesion.renovador = (codigo) async {
        renovaciones++;
        expect(codigo, 'rft_$renovaciones');
        sesion.nuevoAcceso(
          acceso('VECINO', 1800, n: renovaciones),
          'rft_${renovaciones + 1}',
        );
        return Renovacion.lista;
      };
      sesion.entrar(acceso('VECINO', 1800), renovacion: 'rft_1');
      // Hay actividad 20 minutos después de entrar.
      async.elapse(const Duration(minutes: 20));
      sesion.actividad();
      async.elapse(const Duration(minutes: 9, seconds: 30));
      expect(renovaciones, 1);
      expect(sesion.rol, 'VECINO');
      expect(sesion.renovacion, 'rft_2');
      sesion.dispose();
    }, initialTime: DateTime.now());
  });

  test('sin actividad durante la duración cierra por inactividad', () {
    fakeAsync((async) {
      var renovaciones = 0;
      final sesion = Sesion();
      sesion.renovador = (_) async {
        renovaciones++;
        return Renovacion.lista;
      };
      sesion.entrar(acceso('VECINO', 1800), renovacion: 'rft_1');
      async.elapse(const Duration(minutes: 30));
      expect(renovaciones, 0);
      expect(sesion.token, isNull);
      expect(sesion.vencida, isTrue);
      expect(leerAcceso(), isNull);
      sesion.dispose();
    }, initialTime: DateTime.now());
  });

  test('si el servidor rechaza la renovación, cierra la sesión', () {
    fakeAsync((async) {
      final sesion = Sesion();
      sesion.renovador = (_) async => Renovacion.rechazada;
      sesion.entrar(acceso('VECINO', 1800), renovacion: 'rft_1');
      async.elapse(const Duration(minutes: 25));
      sesion.actividad();
      async.elapse(const Duration(minutes: 5));
      expect(sesion.token, isNull);
      expect(sesion.vencida, isTrue);
      sesion.dispose();
    }, initialTime: DateTime.now());
  });

  test('el cliente renueva con /auth/refresh y usa el acceso nuevo', () {
    fakeAsync((async) {
      final rutas = <String>[];
      final sesion = Sesion();
      late String nuevo;
      final cliente = Cliente(
        sesion,
        MockClient((r) async {
          rutas.add('${r.method} ${r.url.path}');
          if (r.url.path.endsWith('/auth/refresh')) {
            expect(jsonDecode(r.body), {'refreshToken': 'rft_1'});
            nuevo = acceso('VECINO', 1800, n: 1);
            return json({
              'accessToken': nuevo,
              'refreshToken': 'rft_2',
              'tokenType': 'Bearer',
              'expiresIn': 1800,
              'rol': 'VECINO',
            });
          }
          return json({'token': r.headers['Authorization']});
        }),
        direccion: 'http://api/api/v1',
      );
      sesion.entrar(acceso('VECINO', 1800), renovacion: 'rft_1');
      async.elapse(const Duration(minutes: 10));
      cliente.pedir('/vecinos/me');
      async.flushMicrotasks();
      // Al minuto 29 renueva, porque hubo actividad a los 10.
      async.elapse(const Duration(minutes: 19));
      async.flushMicrotasks();
      expect(sesion.renovacion, 'rft_2');
      Object? respuesta;
      cliente.pedir('/vecinos/me').then((r) => respuesta = r);
      async.flushMicrotasks();
      expect(respuesta, {'token': 'Bearer $nuevo'});
      expect(rutas, [
        'GET /api/v1/vecinos/me',
        'POST /api/v1/auth/refresh',
        'GET /api/v1/vecinos/me',
      ]);
      // Sin más actividad, cierra 30 minutos después de la última petición.
      async.elapse(const Duration(minutes: 31));
      expect(sesion.token, isNull);
      sesion.dispose();
    }, initialTime: DateTime.now());
  });

  group('página Entrar', () {
    late List<String> rutas;
    late Map<String, dynamic> respuestaLogin;
    late int estadoLogin;

    Future<void> abrir(WidgetTester t, String ruta) async {
      await t.binding.setSurfaceSize(const Size(1280, 1600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        Aplicacion(
          inicial: ruta,
          transporte: MockClient((r) async {
            final ruta = r.url.path.replaceFirst('/api/v1', '');
            rutas.add('${r.method} $ruta');
            if (ruta == '/auth/login') {
              return json(respuestaLogin, estadoLogin);
            }
            if (ruta == '/auth/logout') return http.Response('', 204);
            if (ruta == '/vecinos/me') {
              return json({
                'usuarioId': 'v1',
                'nombre': 'Camila Rojas',
                'email': 'c@example.invalid',
                'telefono': '+56912345678',
                'comuna': 'TEMUCO',
                'barrio': 'Centro',
                'preferencias': {
                  'anticipacionRecordatorioMin': 30,
                  'canales': ['EMAIL'],
                },
              });
            }
            return json({});
          }),
        ),
      );
      await t.pumpAndSettle();
    }

    Uri direccion(WidgetTester t) =>
        GoRouter.of(t.element(find.byType(Scaffold)))
            .routerDelegate
            .currentConfiguration
            .uri;

    Future<void> escribir(WidgetTester t, String email, String clave) async {
      await t.enterText(find.byType(TextField).at(0), email);
      await t.enterText(find.byType(TextField).at(1), clave);
      await t.tap(find.widgetWithText(TextButton, 'Entrar').last);
      await t.pumpAndSettle();
    }

    setUp(() {
      rutas = [];
      estadoLogin = 200;
      respuestaLogin = {};
    });

    testWidgets('campos vacíos: errores sin llamar al servidor', (t) async {
      await abrir(t, '/entrar');
      await escribir(t, '', '');
      expect(find.text('Escribe tu correo.'), findsOneWidget);
      expect(find.text('Escribe tu contraseña.'), findsOneWidget);
      expect(rutas.where((r) => r.contains('/auth/')), isEmpty);
    });

    testWidgets('credenciales inválidas: mensaje genérico y clave borrada', (
      t,
    ) async {
      estadoLogin = 401;
      respuestaLogin = {
        'code': 'CREDENCIALES_INVALIDAS',
        'message': 'Correo o contraseña incorrectos',
      };
      await abrir(t, '/entrar');
      await escribir(t, 'ana@correo.cl', 'mala');
      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      final clave = t.widget<TextField>(find.byType(TextField).at(1));
      expect(clave.controller!.text, isEmpty);
      expect(clave.obscureText, isTrue);
      expect(leerAcceso(), isNull);
      expect(
        find.text('¿Aún no confirmas tu correo? Reenvía la confirmación'),
        findsOneWidget,
      );
    });

    testWidgets('el enlace de confirmación lleva a verificar el correo', (
      t,
    ) async {
      estadoLogin = 401;
      respuestaLogin = {
        'code': 'CREDENCIALES_INVALIDAS',
        'message': 'Correo o contraseña incorrectos',
      };
      await abrir(t, '/entrar');
      await escribir(t, 'ana@correo.cl', 'mala');
      await t.tap(
        find.text('¿Aún no confirmas tu correo? Reenvía la confirmación'),
      );
      await t.pumpAndSettle();
      expect(direccion(t).path, '/verificar-correo');
    });

    testWidgets('cuenta bloqueada: muestra el mensaje del servidor', (t) async {
      estadoLogin = 423;
      respuestaLogin = {
        'code': 'CUENTA_BLOQUEADA',
        'message':
            'Tu cuenta está bloqueada por 15 minutos tras 5 intentos fallidos',
      };
      await abrir(t, '/entrar');
      await escribir(t, 'ana@correo.cl', 'mala');
      expect(
        find.text(
          'Tu cuenta está bloqueada por 15 minutos tras 5 intentos fallidos.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('¿Aún no confirmas tu correo? Reenvía la confirmación'),
        findsNothing,
      );
    });

    testWidgets('cuenta bloqueada: dice a qué hora puede volver a intentar', (
      t,
    ) async {
      estadoLogin = 423;
      respuestaLogin = {
        'code': 'CUENTA_BLOQUEADA',
        'message':
            'Tu cuenta está bloqueada por 15 minutos tras 5 intentos fallidos',
        'details': [
          {
            'campo': 'desbloqueoEn',
            'motivo': 'Bloqueo temporal',
            'valor': '2026-12-04T19:42:00-03:00',
          },
        ],
      };
      await abrir(t, '/entrar');
      await escribir(t, 'ana@correo.cl', 'mala');
      expect(
        find.text(
          'Tu cuenta está bloqueada por 15 minutos tras 5 intentos fallidos. Podrás intentar de nuevo a las 19:42.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('vecina entra, vuelve a la página pedida y sale', (t) async {
      respuestaLogin = {
        'accessToken': acceso('VECINO', 1800),
        'refreshToken': 'rft_1',
        'tokenType': 'Bearer',
        'expiresIn': 1800,
        'rol': 'VECINO',
        'usuarioId': 'v1',
      };
      await abrir(t, '/vecino/perfil');
      expect(direccion(t).path, '/entrar');
      expect(
        find.text('Necesitas entrar con tu cuenta para ver esa página.'),
        findsOneWidget,
      );
      await escribir(t, ' Ana@Correo.cl ', 'clave segura');
      expect(direccion(t).path, '/vecino/perfil');
      expect(rutas, contains('POST /auth/login'));
      expect(leerAcceso(), contains('rft_1'));

      await t.tap(find.text('Salir'));
      await t.pumpAndSettle();
      expect(rutas, contains('POST /auth/logout'));
      expect(leerAcceso(), isNull);
      expect(direccion(t).path, '/');
    });

    testWidgets('comercio entra y va a su resumen', (t) async {
      respuestaLogin = {
        'accessToken': acceso('COMERCIANTE', 43200),
        'refreshToken': 'rft_1',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'rol': 'COMERCIANTE',
        'usuarioId': 'c1',
        'comercioId': 'k1',
      };
      await abrir(t, '/entrar');
      await escribir(t, 'local@correo.cl', 'clave segura');
      expect(direccion(t).path, '/comercio/resumen');
    });
  });
}
