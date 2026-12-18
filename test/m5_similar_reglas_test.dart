import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/publicacion.dart';
import 'package:salvabolsa/screens/comercio/bolsas/validacion.dart';
import 'package:salvabolsa/services/formato.dart';

FormularioPublicacion bueno() => FormularioPublicacion(
  plantillaId: 'p1',
  cantidad: '4',
  valorMinimo: '9.500',
  precio: '2.990',
  inicio: '19:00',
  fin: '20:15',
);

List<String> campos(FormularioPublicacion f) => [
  f.plantillaId,
  f.cantidad,
  f.valorMinimo,
  f.precio,
  f.inicio,
  f.fin,
];

// En diciembre, 15:00 UTC son las 12:00 en Chile.
final mediodia = DateTime.utc(2026, 12, 3, 15);
final borrador = BorradorSimilar.fromJson({
  'publicacionOrigenId': 'x',
  'horarioValido': true,
  'borrador': {
    'plantillaId': 'p1',
    'cantidad': 4,
    'valorMinimoGarantizado': 9500,
    'precioRemate': 2990,
    'ventanaInicio': '2026-12-03T19:00:00-03:00',
    'ventanaFin': '2026-12-03T23:15:00Z',
  },
});

void main() {
  test('copia los datos y usa la hora de Chile', () {
    expect(campos(FormularioPublicacion.de(borrador, ['p1'])), campos(bueno()));
    expect(horaDeCampo(DateTime.utc(2026, 12, 3, 3)), '00:00');
    // En julio Chile está en UTC−4.
    expect(horaDeCampo(DateTime.utc(2026, 7, 3, 23, 5)), '19:05');
  });

  test('no elige un producto archivado', () {
    expect(FormularioPublicacion.de(borrador, ['p2']).plantillaId, '');
  });

  test('acepta datos correctos', () {
    expect(validarPublicacion(bueno(), mediodia), isEmpty);
  });

  final casos = <(void Function(FormularioPublicacion), String)>[
    ((f) => f.plantillaId = '', 'plantillaId'),
    ((f) => f.cantidad = '0', 'cantidad'),
    ((f) => f.cantidad = '1,5', 'cantidad'),
    ((f) => f.valorMinimo = '', 'valorMinimo'),
    ((f) => f.precio = '0', 'precio'),
    ((f) => f.precio = '4751', 'precio'),
    ((f) => f.precio = '4800', 'precio'),
    ((f) => f.inicio = '', 'inicio'),
    ((f) => f.inicio = '25:00', 'inicio'),
    ((f) => f.fin = '', 'fin'),
    ((f) => f.fin = '19:00', 'fin'),
    ((f) => f.fin = '7 pm', 'fin'),
    (
      (f) => f
        ..inicio = '10:00'
        ..fin = '12:00',
      'fin',
    ),
  ];
  for (final (i, (cambio, campo)) in casos.indexed) {
    test('rechaza el caso ${i + 1} en $campo', () {
      final f = bueno();
      cambio(f);
      expect(validarPublicacion(f, mediodia).keys, [campo]);
    });
  }

  test('acepta justo 50 % y un horario que ya empezó', () {
    final f = bueno()
      ..precio = '4.750'
      ..inicio = '10:00'
      ..fin = '12:01';
    expect(validarPublicacion(f, mediodia), isEmpty);
  });

  test('explica cada error', () {
    final f = bueno()..precio = '4800';
    expect(
      validarPublicacion(f, mediodia)['precio'],
      'El descuento debe ser de al menos 50 %.',
    );
    f
      ..precio = '2990'
      ..inicio = '10:00'
      ..fin = '11:00';
    expect(
      validarPublicacion(f, mediodia)['fin'],
      'Este horario ya terminó hoy. Elige uno nuevo.',
    );
  });

  test('calcula el descuento hacia abajo y el total', () {
    expect(resumenPublicacion(bueno()), (descuento: 68, total: 11960));
    expect(resumenPublicacion(bueno()..precio = '4751')?.descuento, 49);
    expect(resumenPublicacion(bueno()..precio = ''), isNull);
    expect(resumenPublicacion(bueno()..precio = '9500'), isNull);
  });

  test('lee horas de 24 horas', () {
    expect(leerHora('19:05'), '19:05');
    expect(leerHora(' 9:05 '), '09:05');
    expect(leerHora('1905'), '19:05');
    for (final malo in ['', '24:00', '19:60', '19', '7 pm', '19:5']) {
      expect(leerHora(malo), isNull, reason: malo);
    }
  });
}
