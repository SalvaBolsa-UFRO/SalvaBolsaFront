// Ejecutar: flutter drive --driver=test_driver/integration_test.dart --target=integration_test/flujo_vecino_test.dart -d chrome --dart-define=E2E_EMAIL=... --dart-define=E2E_PASSWORD=...

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

Future<void> main() async {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const api = String.fromEnvironment('API_URL', defaultValue: direccionApi);
  const correo = String.fromEnvironment('E2E_EMAIL', defaultValue: '');
  const clave = String.fromEnvironment('E2E_PASSWORD', defaultValue: '');
  String? motivo;

  if (correo.trim().isEmpty || clave.isEmpty) {
    motivo = 'Faltan credenciales: define E2E_EMAIL y E2E_PASSWORD';
  } else {
    final cliente = http.Client();
    try {
      final respuesta = await cliente
          .get(Uri.parse('$api/publicaciones/cercanas?comuna=TEMUCO'))
          .timeout(const Duration(seconds: 3));
      if (respuesta.statusCode >= 500 && respuesta.statusCode < 600) {
        motivo = 'Backend no disponible en $api';
      }
    } catch (_) {
      motivo = 'Backend no disponible en $api';
    } finally {
      cliente.close();
    }
  }

  testWidgets(
    'El vecino entra y llega a Descubrir${motivo == null ? '' : ' — $motivo'}',
    (t) async {
      guardarAcceso(null);
      addTearDown(() => guardarAcceso(null));
      await t.pumpWidget(const Aplicacion(inicial: '/entrar', direccion: api));
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField).at(0), correo);
      await t.enterText(find.byType(TextField).at(1), clave);
      final entrar = find.widgetWithText(TextButton, 'Entrar').last;
      await t.ensureVisible(entrar);
      await t.tap(entrar);
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );

      expect(
        GoRouter.of(t.element(find.byType(Scaffold).first))
            .routerDelegate
            .currentConfiguration
            .uri
            .path,
        '/vecino/descubrir',
      );
      expect(find.text('Descubrir'), findsWidgets);
      expect(find.text('Correo o contraseña incorrectos.'), findsNothing);

      await t.pumpWidget(const SizedBox.shrink());
    },
    skip: motivo != null,
  );
}
