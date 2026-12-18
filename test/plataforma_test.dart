import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/plataforma/movil.dart';
import 'package:salvabolsa/services/plataforma.dart';

void main() {
  test('la web y las pruebas no son móvil por defecto', () {
    expect(Plataforma.movil, isFalse);
  });

  test('si el almacén cifrado falla al leer, arranca sin sesión', () async {
    final borradas = <String>[];
    final valor = await leerSesionSinFallar(
      () async => throw Exception('clave del Keystore inválida'),
      () async => borradas.add('sesion'),
    );
    expect(valor, isNull);
    expect(borradas, ['sesion']);
  });

  test('si además borrar falla, igual arranca sin sesión', () async {
    final valor = await leerSesionSinFallar(
      () async => throw Exception('lectura'),
      () async => throw Exception('borrado'),
    );
    expect(valor, isNull);
  });

  test('si el almacén responde, devuelve la sesión guardada', () async {
    final valor = await leerSesionSinFallar(() async => 'tok', () async {});
    expect(valor, 'tok');
  });
}
