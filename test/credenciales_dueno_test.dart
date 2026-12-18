import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/plataforma/credenciales_seguras.dart';
import 'package:salvabolsa/services/autenticacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/credenciales_guardadas.dart';
import 'package:salvabolsa/services/plataforma.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

String tokenDe(String usuario) {
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 600;
  final datos = base64Url.encode(
    utf8.encode(jsonEncode({'sub': usuario, 'rol': 'VECINO', 'exp': exp})),
  );
  return 'cabecera.$datos.firma';
}

/// Entra con [usuario] contra un servidor falso.
Future<(Cliente, Sesion)> entrarComo(String usuario) async {
  final sesion = Sesion();
  final cliente = Cliente(
    sesion,
    MockClient(
      (r) async => r.url.path.endsWith('/auth/login')
          ? http.Response(
              jsonEncode({
                'accessToken': tokenDe(usuario),
                'refreshToken': 'r-$usuario',
              }),
              200,
              headers: {'content-type': 'application/json'},
            )
          : http.Response('', 204),
    ),
  );
  await cliente.iniciarSesion('$usuario@ejemplo.cl', 'Prueba1234');
  return (cliente, sesion);
}

void main() {
  setUp(() {
    guardarAcceso(null);
    Plataforma.credenciales = CredencialesEnMemoria();
  });

  test('entrar con otro usuario borra las credenciales guardadas', () async {
    final (_, a) = await entrarComo('A');
    await Plataforma.credenciales.guardar('k1', '{}');
    a.cerrar(vencio: true); // la sesión de A vence por inactividad
    final (_, b) = await entrarComo('B');
    expect(await Plataforma.credenciales.leer('k1'), isNull);
    a.dispose();
    b.dispose();
  });

  test('volver a entrar con el mismo usuario las conserva', () async {
    final (_, a) = await entrarComo('A');
    await Plataforma.credenciales.guardar('k1', '{}');
    a.cerrar(vencio: true);
    final (_, otra) = await entrarComo('A');
    expect(await Plataforma.credenciales.leer('k1'), '{}');
    a.dispose();
    otra.dispose();
  });

  test('cerrar sesión ya vencida igual borra las credenciales', () async {
    final (cliente, sesion) = await entrarComo('A');
    await Plataforma.credenciales.guardar('k1', '{}');
    sesion.cerrar(vencio: true);
    await cliente.cerrarSesion();
    expect(await Plataforma.credenciales.leer('k1'), isNull);
    sesion.dispose();
  });

  group('en el almacén cifrado', () {
    late AlmacenCredenciales almacen;
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      almacen = CredencialesSeguras(const FlutterSecureStorage());
    });

    test('borrar todo justo después de guardar no deja nada', () async {
      final guardado = almacen.guardar('k1', '{}');
      await almacen.borrarTodo();
      await guardado;
      expect(await almacen.leer('k1'), isNull);
    });

    test('otro usuario no ve las del anterior', () async {
      await almacen.paraUsuario('A');
      await almacen.guardar('k1', '{}');
      await almacen.paraUsuario('B');
      expect(await almacen.leer('k1'), isNull);
    });
  });
}
