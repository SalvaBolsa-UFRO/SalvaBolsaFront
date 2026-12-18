import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/services/enlace_correo.dart';

void main() {
  const token = 'abcdefghijklmnop1234';

  test('extrae el token del enlace del correo o admite el token pegado', () {
    expect(
      tokenDeEnlace('http://localhost:5173/verificar-correo?token=$token'),
      token,
    );
    expect(tokenDeEnlace('  $token '), token);
  });

  test('rechaza texto, enlaces sin token y tokens ambiguos', () {
    for (final texto in [
      'hola',
      'http://localhost:5173/verificar-correo',
      'https://salvabolsa.test/verificar-correo?token=$token&token=$token',
      'https://salvabolsa.test/verificar-correo?token=%FF',
      'ftp://salvabolsa.test/verificar-correo?token=$token',
    ]) {
      expect(tokenDeEnlace(texto), isNull);
    }
  });

  test('comprueba que el enlace corresponde al trámite abierto', () {
    expect(
      tokenDeEnlace(
        'https://salvabolsa.test/restablecer-password?token=$token',
        ruta: '/verificar-correo',
      ),
      isNull,
    );
    expect(
      tokenDeEnlace(
        'salvabolsa://app/restablecer-password?token=$token',
        ruta: '/restablecer-password',
      ),
      token,
    );
  });
}
