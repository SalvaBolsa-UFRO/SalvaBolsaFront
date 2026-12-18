import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/models/compra.dart';
import 'package:salvabolsa/services/autenticacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/credenciales_guardadas.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;
import 'm4_pantallas_test.dart' show abrir, ir, pulsar;

const credencial = '/vecino/rescates/k1/credencial';
const aviso = 'Sin conexión: mostramos la credencial guardada.';

ApiFalsa conCredencial({Duration vigencia = const Duration(hours: 3)}) {
  final api = ApiFalsa()..rescates.add(pedidoFalso('k1', 'CONFIRMADA'));
  api.credenciales['k1'] = credencialFalsa(
    api.rescates.first,
    expiraEn: clock.now().add(vigencia),
  );
  return api;
}

/// Sale de la credencial y vuelve a abrirla: la página se crea de nuevo.
Future<void> reabrir(WidgetTester t) async {
  ir(t, '/vecino/perfil');
  await t.pumpAndSettle();
  ir(t, credencial);
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    guardarAcceso(null);
    Plataforma.credenciales = CredencialesEnMemoria();
  });

  test('toJson y fromJson conservan la credencial', () {
    final original = Credencial.fromJson(
      credencialFalsa(pedidoFalso('k1', 'CONFIRMADA')),
    );
    final copia = Credencial.fromJson(original.toJson());
    expect(copia.qrToken, original.qrToken);
    expect(copia.codigoRespaldo, original.codigoRespaldo);
    expect(copia.expiraEn, original.expiraEn);
    expect(copia.limiteRetiro, original.limiteRetiro);
    expect(copia.items.length, original.items.length);
    expect(copia.items.first.nombre, original.items.first.nombre);
  });

  testWidgets('sin conexión muestra la credencial guardada', (t) async {
    final api = await abrir(t, credencial, 'VECINO', api: conCredencial());
    expect(find.text('482913'), findsOneWidget);
    expect(find.text(aviso), findsNothing);
    api.sinConexion = true;
    await reabrir(t);
    expect(find.text('482913'), findsOneWidget);
    expect(find.text(aviso), findsOneWidget);
  });

  testWidgets('la guardada vencida no se muestra', (t) async {
    final api = await abrir(
      t,
      credencial,
      'VECINO',
      api: conCredencial(vigencia: const Duration(minutes: -1)),
    );
    api.sinConexion = true;
    await reabrir(t);
    expect(find.text('482913'), findsNothing);
    expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
  });

  testWidgets('un 404 no usa la guardada', (t) async {
    final api = await abrir(t, credencial, 'VECINO', api: conCredencial());
    api.fallo = {'estado': 404, 'mensaje': 'No existe.'};
    await reabrir(t);
    expect(find.text('482913'), findsNothing);
    expect(find.text(aviso), findsNothing);
  });

  test('cerrar sesión borra las credenciales guardadas', () async {
    await Plataforma.credenciales.guardar('k1', '{}');
    final sesion = Sesion()..entrar(tokenPrueba('VECINO', 600));
    final cliente = Cliente(
      sesion,
      MockClient((_) async => http.Response('', 204)),
    );
    await cliente.cerrarSesion();
    expect(await Plataforma.credenciales.leer('k1'), isNull);
    sesion.dispose();
  });

  testWidgets('sin conexión Mis rescates ofrece las credenciales guardadas', (
    t,
  ) async {
    final api = await abrir(t, credencial, 'VECINO', api: conCredencial());
    api.sinConexion = true;
    ir(t, '/vecino/rescates');
    await t.pumpAndSettle();
    await pulsar(t, find.text('Ver credencial del pedido P-20260924-k1'));
    expect(find.text('482913'), findsOneWidget);
    expect(find.text(aviso), findsOneWidget);
  });

  testWidgets('Mis rescates no ofrece las guardadas vencidas', (t) async {
    final api = await abrir(
      t,
      credencial,
      'VECINO',
      api: conCredencial(vigencia: const Duration(minutes: -1)),
    );
    api.sinConexion = true;
    ir(t, '/vecino/rescates');
    await t.pumpAndSettle();
    expect(find.textContaining('Ver credencial del pedido'), findsNothing);
  });

  testWidgets('sin conexión la credencial se oculta al vencer', (t) async {
    final api = await abrir(
      t,
      credencial,
      'VECINO',
      api: conCredencial(vigencia: const Duration(seconds: 30)),
    );
    api.sinConexion = true;
    await reabrir(t);
    expect(find.text('482913'), findsOneWidget);
    await t.pump(const Duration(seconds: 32));
    await t.pumpAndSettle();
    expect(find.text('482913'), findsNothing);
  });
}
