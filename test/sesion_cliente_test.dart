import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/app/rutas.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

String tokenPrueba(String rol, int segundos) {
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + segundos;
  final contenido = base64Url.encode(
    utf8.encode(jsonEncode({'rol': rol, 'exp': exp})),
  );
  return 'cabecera.$contenido.firma';
}

void main() {
  late Sesion sesion;
  setUp(() {
    guardarAcceso(null);
    sesion = Sesion();
  });
  tearDown(() => sesion.dispose());
  test('conserva el rol al recargar y borra el acceso vencido', () {
    expect(sesion.entrar(tokenPrueba('VECINO', 300)), isTrue);
    final otra = Sesion();
    expect(otra.rol, 'VECINO');
    otra.dispose();
    expect(sesion.entrar(tokenPrueba('VECINO', -1)), isFalse);
    expect(leerAcceso(), isNull);
  });
  test('solo vuelve a direcciones internas del mismo rol', () {
    expect(
      despuesDeEntrar('/vecino/perfil/datos', 'VECINO'),
      '/vecino/perfil/datos',
    );
    for (final destino in [
      '//otro.test',
      'https://otro.test/vecino/perfil',
      '/vecino/desconocida',
      '/comercio/saldo',
    ]) {
      expect(despuesDeEntrar(destino, 'VECINO'), descubrir);
    }
  });
  test('envía el prefijo, sesión y JSON y cierra al recibir 401', () async {
    final token = tokenPrueba('VECINO', 600);
    sesion.entrar(token);
    final cliente = Cliente(
      sesion,
      MockClient((req) async {
        expect(req.url.path, '/api/v1/vecinos/me');
        expect(req.headers['Authorization'], 'Bearer $token');
        expect(
          jsonDecode(
            req.bodyBytes.isEmpty ? 'null' : utf8.decode(req.bodyBytes),
          ),
          {'nombre': 'Inés'},
        );
        return http.Response(
          '{"code":"SESION_INVALIDA","message":"Entra de nuevo"}',
          401,
        );
      }),
      direccion: 'http://localhost/api/v1/',
    );
    await expectLater(
      cliente.pedir('/vecinos/me', metodo: 'PATCH', cuerpo: {'nombre': 'Inés'}),
      throwsA(
        isA<ErrorApi>().having((e) => e.codigo, 'código', 'SESION_INVALIDA'),
      ),
    );
    expect(sesion.token, isNull);
  });
  test('sin conexión conserva la sesión', () async {
    sesion.entrar(tokenPrueba('VECINO', 600));
    final cliente = Cliente(
      sesion,
      MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(
      cliente.pedir('/vecinos/me'),
      throwsA(
        isA<ErrorApi>().having((e) => e.codigo, 'código', 'SIN_CONEXION'),
      ),
    );
    expect(sesion.rol, 'VECINO');
  });
}
