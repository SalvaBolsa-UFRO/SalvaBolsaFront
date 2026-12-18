import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/screens/comercio/bolsas/validacion.dart';
import 'package:salvabolsa/widgets/formulario.dart';

void main() {
  test('pone el punto de miles al escribir', () {
    expect(conMiles('6700'), '6.700');
    expect(conMiles('1234567'), '1.234.567');
    expect(conMiles('990'), '990');
    const f = FormatoMiles();
    final v = f.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '6.7000',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    expect(v.text, '67.000');
    expect(v.selection.end, 6);
  });

  test('las horas van de 07:00 a 21:00 y el fin después del inicio', () {
    final madrugada = DateTime.utc(2026, 12, 4, 5); // 02:00 en Chile
    expect(horasInicio(madrugada).first, '07:00');
    expect(horasInicio(madrugada).last, '20:45');
    final fin = horasFin(madrugada, inicio: '10:00');
    expect(fin.first, '10:15');
    expect(fin.last, '21:00');
  });
}
