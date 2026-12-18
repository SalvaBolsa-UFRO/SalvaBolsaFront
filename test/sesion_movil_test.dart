import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/services/autenticacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/sesion/memoria.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

import 'sesion_cliente_test.dart' show tokenPrueba;

void main() {
  final valores = <String?>[];
  setUp(() {
    valores.clear();
    accesoGuardado = null;
    alGuardar = (valor) async => valores.add(valor);
  });
  tearDown(() {
    accesoGuardado = null;
    alGuardar = null;
  });

  test('guardar avisa al almacén del teléfono', () async {
    guardarAcceso('x');
    guardarAcceso(null);
    await accesoAlDia();
    expect(valores, ['x', null]);
    expect(accesoGuardado, isNull);
  });

  test('restaura la sesión guardada', () {
    accesoGuardado = tokenPrueba('VECINO', 600);
    final sesion = Sesion();
    expect(sesion.rol, 'VECINO');
    sesion.dispose();
  });

  test('acceso vencido al reabrir pide entrar', () async {
    accesoGuardado = tokenPrueba('VECINO', -1);
    final sesion = Sesion();
    expect(sesion.token, isNull);
    expect(sesion.vencida, isTrue);
    await accesoAlDia();
    expect(valores.last, isNull);
    sesion.dispose();
  });

  test('las escrituras al almacén quedan en orden aunque una tarde', () async {
    final terminadas = <String?>[];
    alGuardar = (valor) async {
      if (valor == 'x') {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      terminadas.add(valor);
    };
    guardarAcceso('x');
    guardarAcceso(null);
    await accesoAlDia();
    expect(terminadas, ['x', null]);
  });

  test('salir espera a que se borre el acceso del teléfono', () async {
    final borrado = Completer<void>();
    alGuardar = (valor) => valor == null ? borrado.future : Future.value();
    final sesion = Sesion()..entrar(tokenPrueba('VECINO', 600));
    final cliente = Cliente(
      sesion,
      MockClient((_) async => http.Response('', 204)),
    );
    var salio = false;
    final salida = cliente.cerrarSesion().then((_) => salio = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(salio, isFalse);
    borrado.complete();
    await salida;
    expect(salio, isTrue);
    sesion.dispose();
  });
}
