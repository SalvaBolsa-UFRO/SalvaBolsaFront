import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/plantilla.dart';
import 'package:salvabolsa/models/vecino.dart';
import 'package:salvabolsa/screens/comercio/productos/validacion.dart';
import 'package:salvabolsa/screens/vecino/perfil/validacion_perfil.dart';
import 'package:salvabolsa/services/formato.dart';

const perfil = Perfil(
  usuarioId: 'v1',
  nombre: 'Camila Rojas',
  email: 'c@example.invalid',
  telefono: '+56912345678',
  comuna: 'TEMUCO',
  barrio: 'Barrio Uno',
  preferencias: Preferencias(30, ['EMAIL']),
);

void main() {
  group('formato', () {
    test('pesos con punto de miles', () {
      expect(pesos(9500), r'$9.500');
      expect(pesos(1234567), r'$1.234.567');
      expect(pesos(0), r'$0');
    });
    test('lee montos enteros mayores que 0', () {
      expect(leerPesos('9500'), 9500);
      expect(leerPesos(r' $ 9.500 '), 9500);
      for (final malo in ['', '0', '9,5', '9.50', '-3', 'abc', '95.00']) {
        expect(leerPesos(malo), isNull, reason: malo);
      }
    });
    test('celular chileno', () {
      expect(leerTelefono('9 1234 5678'), '+56912345678');
      expect(leerTelefono('+56 9 1234-5678'), '+56912345678');
      expect(leerTelefono('8 1234 5678'), isNull);
      expect(telefono('+56912345678'), '+56 9 1234 5678');
    });
    test('hora de Chile en verano e invierno', () {
      // Diciembre: UTC−3. Julio: UTC−4.
      expect(fechaHora(DateTime.utc(2026, 12, 4, 17, 5)), '4 dic 2026, 14:05');
      expect(fechaHora(DateTime.utc(2026, 7, 1, 16)), '1 jul 2026, 12:00');
    });
    test('cambio de hora el primer sábado de abril y de septiembre', () {
      // 2026: sábado 4 de abril y sábado 5 de septiembre, a las 24:00.
      expect(horaChile(DateTime.utc(2026, 4, 5, 2, 59)).hour, 23);
      expect(horaChile(DateTime.utc(2026, 4, 5, 3)).hour, 23);
      expect(horaChile(DateTime.utc(2026, 9, 6, 3, 59)).hour, 23);
      expect(horaChile(DateTime.utc(2026, 9, 6, 4)).hour, 1);
    });
    test('iniciales, largo y zona', () {
      expect(iniciales('  camila rojas muñoz '), 'CR');
      expect(largo(' 🍞ab '), 3);
      expect(zona(barrio: ' ', comuna: 'PADRE_LAS_CASAS'), 'Padre Las Casas');
      expect(zona(barrio: 'Centro', comuna: 'TEMUCO'), 'Centro, Temuco');
    });
  });

  group('producto', () {
    test('sin alérgenos no se combina con otros', () {
      expect(alternarAlergeno(['GLUTEN'], sinAlergenos), [sinAlergenos]);
      expect(alternarAlergeno([sinAlergenos], 'HUEVO'), ['HUEVO']);
      expect(alternarAlergeno(['HUEVO', 'SOYA'], 'HUEVO'), ['SOYA']);
    });
    test('vacío: un error por campo', () {
      final r = validarProducto(FormularioProducto());
      expect(r.datos, isNull);
      expect(r.errores.keys, [
        'nombre',
        'categoria',
        'descripcion',
        'alergenos',
        'valor',
      ]);
    });
    test('espacios no cuentan y se recortan', () {
      final r = validarProducto(
        FormularioProducto(
          nombre: '  Pan  ',
          categoria: 'LACTEOS',
          descripcion: ' leche ',
          alergenos: ['LECHE_LACTOSA'],
          valor: '4.500',
        ),
      );
      expect(r.errores, isEmpty);
      expect(r.datos!.toJson(), {
        'nombre': 'Pan',
        'categoria': 'LACTEOS',
        'descripcionContenido': 'leche',
        'alergenos': ['LECHE_LACTOSA'],
        'valorReferencia': 4500,
      });
      expect(
        validarProducto(FormularioProducto(nombre: '   ')).errores['nombre'],
        'Escribe un nombre.',
      );
    });
    test('largos máximos', () {
      final r = validarProducto(
        FormularioProducto(nombre: 'a' * 61, descripcion: 'b' * 201),
      );
      expect(r.errores['nombre'], 'Usa 60 caracteres como máximo.');
      expect(r.errores['descripcion'], 'Usa 200 caracteres como máximo.');
    });
  });

  group('perfil', () {
    test('solo envía lo que cambió', () {
      final r = validarDatos(
        nombre: ' Camila Rojas ',
        telefono: '9 8765 4321',
        comuna: 'TEMUCO',
        barrio: 'Barrio Uno',
        perfil: perfil,
      );
      expect(r.cambios, {'telefono': '+56987654321'});
    });
    test('barrio vacío se envía para borrarlo', () {
      final r = validarDatos(
        nombre: 'Camila Rojas',
        telefono: '+56912345678',
        comuna: 'PADRE_LAS_CASAS',
        barrio: '  ',
        perfil: perfil,
      );
      expect(r.cambios, {'comuna': 'PADRE_LAS_CASAS', 'barrio': ''});
    });
    test('errores de datos', () {
      final r = validarDatos(
        nombre: ' ',
        telefono: '123',
        comuna: 'TEMUCO',
        barrio: 'x' * 81,
        perfil: perfil,
      );
      expect(r.cambios, isNull);
      expect(r.errores.keys, ['nombre', 'telefono', 'barrio']);
    });
    test('preferencias: juntas, al menos un canal, sin cambios no envía', () {
      expect(
        validarPreferencias(minutos: 30, elegidos: [], perfil: perfil).cambios,
        isNull,
      );
      expect(
        validarPreferencias(
          minutos: 30,
          elegidos: ['EMAIL'],
          perfil: perfil,
        ).cambios,
        isEmpty,
      );
      expect(
        validarPreferencias(
          minutos: 60,
          elegidos: ['SMS', 'EMAIL'],
          perfil: perfil,
        ).cambios,
        {
          'preferencias': {
            'anticipacionRecordatorioMin': 60,
            'canales': ['EMAIL', 'SMS'],
          },
        },
      );
      expect(opcionesRecordatorio(45), [15, 30, 45, 60]);
    });
  });
}
