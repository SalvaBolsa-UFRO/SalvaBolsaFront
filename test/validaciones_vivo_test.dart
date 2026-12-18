import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/compra.dart';
import 'package:salvabolsa/screens/publico/validacion_cuentas.dart';
import 'package:salvabolsa/widgets/formulario.dart';

String escribir(String texto) => const FormatoCelular()
    .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: texto))
    .text;

void main() {
  test('el celular solo admite 9 dígitos', () {
    expect(escribir('9abc1234'), '91234');
    expect(escribir('9123456789999'), '912345678');
    expect(escribir('+56 9 1234 5678'), '912345678');
  });

  test('aviso en vivo del celular', () {
    expect(avisoCelular(''), isNull);
    expect(avisoCelular('812345678'), 'Los celulares en Chile empiezan con 9.');
    expect(avisoCelular('9123'), 'Faltan 5 dígitos.');
    expect(avisoCelular('91234567'), 'Falta 1 dígito.');
    expect(avisoCelular('912345678'), isNull);
  });

  test('reglas de la contraseña (RF-01)', () {
    bool todas(String c) => reglasPassword(c).every((r) => r.$2);
    expect(todas('123456789012345678901'), isFalse); // sin letras
    expect(reglasPassword('123456789012345678901')[1].$2, isFalse);
    expect(todas('abcdefgh'), isFalse); // sin números
    expect(todas('abc123'), isFalse); // corta
    expect(todas('a1' * 37), isFalse); // 74 caracteres
    expect(todas('salva2026'), isTrue);
  });

  test('texto de bolsas reservadas', () {
    expect(
      textoRetenidas(1, 3),
      'Tienes 1 bolsa reservada (máximo 3 a la vez).',
    );
    expect(
      textoRetenidas(2, 3),
      'Tienes 2 bolsas reservadas (máximo 3 a la vez).',
    );
  });
}
