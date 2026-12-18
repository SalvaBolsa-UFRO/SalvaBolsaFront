import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

void main() {
  test('si el servidor no contesta, avisa en vez de esperar sin fin', () async {
    guardarAcceso(null);
    final sesion = Sesion();
    final nunca = Completer<http.Response>();
    final cliente = Cliente(
      sesion,
      MockClient((_) => nunca.future),
      espera: const Duration(milliseconds: 50),
    );
    await expectLater(
      cliente.pedir('/auth/login', metodo: 'POST', autenticado: false),
      throwsA(
        isA<ErrorApi>()
            .having((e) => e.codigo, 'codigo', 'SIN_RESPUESTA')
            .having((e) => e.mensaje, 'mensaje', contains('no responde')),
      ),
    );
    sesion.dispose();
  });
}
