import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/comercio.dart';
import 'package:salvabolsa/models/finanzas.dart';
import 'package:salvabolsa/screens/comercio/local/reglas_local.dart';
import 'package:salvabolsa/screens/comercio/resumen/resumen.dart';
import 'package:salvabolsa/screens/comercio/saldo/saldo.dart';
import 'package:salvabolsa/services/cliente.dart';

import 'apoyo/api_dinero.dart';

void main() {
  final antes = PerfilLocal.fromJson(perfilLocalFalso());
  RevisionLocal revisar({
    String nombre = 'Panadería Los Aromos',
    String direccion = 'Av. Alemania 0845',
    String comuna = 'TEMUCO',
    String telefono = '991234567',
    String? cierre = '21:00',
    String? inicio = '19:00',
    String? fin = '20:15',
  }) => revisarLocal(
    antes,
    nombre: nombre,
    direccion: direccion,
    comuna: comuna,
    telefono: telefono,
    cierre: cierre,
    inicio: inicio,
    fin: fin,
  );

  group('perfil del local', () {
    test('sin cambios no envía nada', () {
      final r = revisar();
      expect(r.errores, isEmpty);
      expect(r.cambios, isEmpty);
    });

    test('envía solo lo que cambió, con el celular normalizado', () {
      final r = revisar(telefono: '9 8765 4321', fin: '20:30');
      expect(r.cambios, {
        'telefonoContacto': '+56987654321',
        'horarioHabitualRetiro': {'inicio': '19:00', 'fin': '20:30'},
      });
    });

    test('rechaza vacíos, celular y horario', () {
      final r = revisar(
        nombre: '  ',
        direccion: '',
        telefono: '2123',
        fin: '21:15',
      );
      expect(r.errores.keys, [
        'nombreComercial',
        'direccion',
        'telefonoContacto',
        'horarioHabitualRetiro.fin',
      ]);
      expect(r.errores['horarioHabitualRetiro.fin'], contains('21:00'));
      expect(
        revisar(inicio: '20:00', fin: '19:45').errores.values.single,
        'Debe terminar después de empezar.',
      );
      expect(revisar(cierre: null).errores.keys, ['horaCierre']);
    });

    test('horas de 15 en 15 minutos, conservando la guardada', () {
      final h = cuartosDeHora(despues: '19:00', hasta: '20:00');
      expect(h, ['19:15', '19:30', '19:45', '20:00']);
      expect(cuartosDeHora(), hasLength(96));
      expect(
        cuartosDeHora(despues: '19:00', hasta: '20:00', actual: '19:50'),
        contains('19:50'),
      );
      expect(
        cuartosDeHora(despues: '19:00', hasta: '20:00', actual: '20:10'),
        isNot(contains('20:10')),
      );
    });

    test('errores del servidor junto al campo', () {
      expect(
        erroresLocalServidor(
          const ErrorApi(
            409,
            'CAMBIO_RESTRINGIDO',
            'Hay operaciones pendientes.',
            campos: ['horaCierre', 'direccion'],
          ),
        ),
        {'horaCierre': errorRestringido, 'direccion': errorRestringido},
      );
      expect(
        erroresLocalServidor(
          const ErrorApi(
            422,
            'VENTANA_INVALIDA',
            'El inicio debe ser anterior al fin.',
            campos: ['horarioHabitualRetiro'],
          ),
        ).keys,
        ['horarioHabitualRetiro.fin'],
      );
      expect(erroresLocalServidor(errorInesperado), isEmpty);
    });
  });

  group('resumen y saldo', () {
    test('lee el resumen del contrato (RF-12)', () {
      final r = ResumenSemanal.fromJson(resumenFalso());
      expect(r.ingresos, r.montoRetiros + r.montoCompensaciones);
      expect(semana(r), '30 nov al 6 dic');
      expect(semanaVacia(r), isFalse);
      expect(r.pendientesHoy.single.ventana.limiteRetiro.isUtc, isTrue);
      expect(bolsas(1), '1 bolsa');
      expect(bolsas(2), '2 bolsas');
    });

    test('dirección del saldo con las dos listas de páginas', () {
      expect(rutaSaldoEn(), '/comercio/saldo');
      expect(rutaSaldoEn(retiros: 1), '/comercio/saldo?pagina=2');
      expect(
        rutaSaldoEn(retiros: 1, movimientos: 2),
        '/comercio/saldo?pagina=2&movimientos=3',
      );
    });
  });
}
