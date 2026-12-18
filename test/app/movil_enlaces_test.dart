import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/services/plataforma.dart';

import 'cuentas_pantallas_test.dart' show abrir, campo, pulsar, ultimoCuerpo;

const token = 'abcdefghijklmnop1234';
const boton = 'Continuar';
const etiqueta = 'Pega el enlace del correo';
const confirmar = '/auth/verificacion-email/confirmar';

void main() {
  setUp(() => Plataforma.movil = true);
  tearDown(() => Plataforma.movil = false);

  testWidgets('pegar el enlace confirma el correo una sola vez', (t) async {
    final api = await abrir(t, '/verificar-correo', ancho: 360);
    api.enlaces[token] = 'VIGENTE';
    await t.enterText(
      campo(0),
      'http://localhost:5173/verificar-correo?token=$token',
    );
    await pulsar(t, find.text(boton));

    expect(api.contar('POST', confirmar), 1);
    expect(ultimoCuerpo(api, confirmar), {'token': token});
    expect(find.text('Tu correo quedó confirmado'), findsOneWidget);
  });

  testWidgets('un enlace de otro trámite muestra error sin enviarlo', (
    t,
  ) async {
    final api = await abrir(t, '/verificar-correo', ancho: 360);
    await t.enterText(
      campo(0),
      'http://localhost:5173/restablecer-password?token=$token',
    );
    await pulsar(t, find.text(boton));

    expect(find.text('El enlace no es válido.'), findsOneWidget);
    expect(api.contar('POST', confirmar), 0);
  });

  testWidgets('se llega desde recuperar y se guarda la contraseña nueva', (
    t,
  ) async {
    final api = await abrir(t, '/recuperar-password', ancho: 360);
    api.enlaces[token] = 'VIGENTE';
    await pulsar(t, find.text('Pegar enlace de recuperación'));
    expect(find.text(etiqueta), findsOneWidget);
    await t.enterText(
      campo(0),
      'http://localhost:5173/restablecer-password?token=$token',
    );
    await pulsar(t, find.text(boton));
    expect(find.text('Contraseña nueva'), findsOneWidget);
    await t.enterText(campo(0), 'NuevaClave2026');
    await pulsar(t, find.text('Guardar contraseña'));

    expect(ultimoCuerpo(api, '/auth/password/restablecer'), {
      'token': token,
      'nuevaPassword': 'NuevaClave2026',
    });
    expect(find.text('Tu contraseña cambió'), findsOneWidget);
  });

  testWidgets('la web conserva las pantallas sin campo para pegar', (t) async {
    Plataforma.movil = false;
    for (final ruta in ['/verificar-correo', '/restablecer-password']) {
      await abrir(t, ruta);
      expect(find.text(etiqueta), findsNothing);
    }
  });
}
