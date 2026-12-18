import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/services/configuracion.dart';

void main() {
  final origen = Uri.parse('https://app.salvabolsa.cl/');

  test('Lee config.json y devuelve la dirección sin la barra final', () async {
    Uri? urlPedida;
    final cliente = MockClient((solicitud) async {
      urlPedida = solicitud.url;
      return http.Response(
        '{"apiUrl":"https://api.salvabolsa.cl/api/v1/"}',
        200,
      );
    });
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'https://api.salvabolsa.cl/api/v1');
    expect(urlPedida, Uri.parse('https://app.salvabolsa.cl/config.json'));
  });

  test('Usa el respaldo cuando apiUrl está vacío', () async {
    final cliente = MockClient((_) async => http.Response('{"apiUrl":""}', 200));
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'http://respaldo/api/v1');
  });

  test('Usa el respaldo cuando config.json responde con 404', () async {
    final cliente = MockClient(
      (_) async => http.Response(
        '{"apiUrl":"https://api.salvabolsa.cl/api/v1/"}',
        404,
      ),
    );
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'http://respaldo/api/v1');
  });

  test('Usa el respaldo cuando el JSON es inválido', () async {
    final cliente = MockClient((_) async => http.Response('{', 200));
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'http://respaldo/api/v1');
  });

  test('Usa el respaldo cuando el esquema es ftp', () async {
    final cliente = MockClient(
      (_) async => http.Response('{"apiUrl":"ftp://x/api"}', 200),
    );
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'http://respaldo/api/v1');
  });

  test('Usa el respaldo cuando el cliente lanza una excepción', () async {
    final cliente = MockClient((_) async {
      throw Exception('Falló la conexión');
    });
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
    );

    expect(direccion, 'http://respaldo/api/v1');
  });

  test('Usa el respaldo cuando se supera el tiempo de espera', () async {
    final cliente = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      return http.Response(
        '{"apiUrl":"https://api.salvabolsa.cl/api/v1/"}',
        200,
      );
    });
    addTearDown(cliente.close);

    final direccion = await leerDireccionApi(
      cliente,
      origen,
      respaldo: 'http://respaldo/api/v1',
      espera: const Duration(milliseconds: 10),
    );

    expect(direccion, 'http://respaldo/api/v1');
  });
}
