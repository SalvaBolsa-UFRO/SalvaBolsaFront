import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/screens/publico/ayuda.dart';
import 'package:salvabolsa/screens/publico/validacion_cuentas.dart';
import 'package:salvabolsa/services/cliente.dart';

Map<String, String> erroresComercio({
  String rut = '76.543.210-3',
  String cierre = '21:00',
  String inicio = '19:00',
  String fin = '20:15',
  String telefono = '9 1234 5678',
}) => validarComercio(
  nombre: 'Manuel',
  email: 'local@correo.cl',
  telefono: telefono,
  password: 'Aromos2026',
  rut: rut,
  patente: '4012587',
  nombreComercial: 'Panadería Los Aromos',
  direccion: 'Av. Alemania 0845',
  comuna: 'TEMUCO',
  telefonoLocal: '+56991234567',
  cierre: cierre,
  inicio: inicio,
  fin: fin,
  acepta: true,
).errores;

void main() {
  test('RUT: lee con puntos o sin guion y valida con módulo 11', () {
    expect(leerRut('76.543.210-3'), '76543210-3');
    expect(leerRut('765432103'), '76543210-3');
    expect(leerRut('10.000.013-k'), '10000013-K');
    expect(leerRut('7654-3'), isNull);
    expect(rutValido('76543210-3'), isTrue);
    expect(rutValido('76543210-9'), isFalse);
    expect(rutValido('10000013-K'), isTrue);
    expect(rutValido('10000004-0'), isTrue);
  });

  test('registro comercial: rechaza números cortos y de relleno', () {
    for (final rut in ['111111-1', '11.111.111-1', '111111111', '00000000-0']) {
      expect(rutValido(rut), isFalse);
      expect(erroresComercio(rut: rut), contains('rutComercial'));
    }
  });

  test('contraseña: de 8 a 72 caracteres con letras y números', () {
    expect(revisarPassword(''), 'Escribe una contraseña.');
    expect(revisarPassword('abc123'), 'Usa al menos 8 caracteres.');
    expect(revisarPassword('solamenteletras'), 'Usa letras y números.');
    expect(revisarPassword('12345678'), 'Usa letras y números.');
    expect(revisarPassword('a1' * 37), 'Usa 72 caracteres como máximo.');
    expect(revisarPassword('Rescate2026'), isNull);
  });

  test('vecino: errores por campo y cuerpo del contrato', () {
    final vacio = validarVecino(
      nombre: ' ',
      email: 'x',
      telefono: '123',
      password: 'abc',
      comuna: null,
      barrio: '',
      acepta: false,
    );
    expect(vacio.cuerpo, isNull);
    expect(vacio.errores.keys, [
      'nombre',
      'email',
      'telefono',
      'password',
      'comuna',
      'aceptaTerminos',
    ]);
    expect(
      validarVecino(
        nombre: 'A',
        email: 'a@b.cl',
        telefono: '912345678',
        password: 'Rescate2026',
        comuna: 'TEMUCO',
        barrio: '',
        acepta: true,
      ).errores['nombre'],
      'Usa al menos 2 caracteres.',
    );
    final bien = validarVecino(
      nombre: ' Camila Rojas ',
      email: ' camila@correo.cl ',
      telefono: '9 8765 4321',
      password: 'Rescate2026',
      comuna: 'PADRE_LAS_CASAS',
      barrio: '',
      acepta: true,
    );
    expect(bien.cuerpo, {
      'nombre': 'Camila Rojas',
      'email': 'camila@correo.cl',
      'telefono': '+56987654321',
      'password': 'Rescate2026',
      'comuna': 'PADRE_LAS_CASAS',
      'aceptaTerminos': true,
    });
  });

  test('comercio: RUT, horario y cierre', () {
    expect(erroresComercio(), isEmpty);
    expect(erroresComercio(rut: '76543210-9'), {
      'rutComercial': 'RUT inválido.',
    });
    expect(erroresComercio(rut: '76-3').keys, ['rutComercial']);
    expect(
      erroresComercio(fin: '19:00')['local.horarioHabitualRetiro.fin'],
      'Debe terminar después de empezar.',
    );
    expect(
      erroresComercio(fin: '21:30')['local.horarioHabitualRetiro.fin'],
      'Debe terminar a más tardar a la hora de cierre (21:00).',
    );
    expect(erroresComercio(fin: '21:00'), isEmpty);
    expect(erroresComercio(cierre: '25:00').keys, ['local.horaCierre']);
    expect(erroresComercio(telefono: '22 123 4567').keys, [
      'responsable.telefono',
    ]);
  });

  test('comercio: cuerpo con las rutas del contrato', () {
    final r = validarComercio(
      nombre: 'Manuel',
      email: 'local@correo.cl',
      telefono: '9 1234 5678',
      password: 'Aromos2026',
      rut: '76.543.210-3',
      patente: ' 4012587 ',
      nombreComercial: 'Panadería Los Aromos',
      direccion: 'Av. Alemania 0845',
      comuna: 'TEMUCO',
      telefonoLocal: '9 9123 4567',
      cierre: '2100',
      inicio: '19:00',
      fin: '20:15',
      acepta: true,
    );
    expect(r.cuerpo, {
      'responsable': {
        'nombre': 'Manuel',
        'email': 'local@correo.cl',
        'telefono': '+56912345678',
        'password': 'Aromos2026',
      },
      'rutComercial': '76543210-3',
      'credencialHabilitante': {
        'tipo': 'PATENTE_COMERCIAL',
        'numero': '4012587',
      },
      'local': {
        'nombreComercial': 'Panadería Los Aromos',
        'direccion': 'Av. Alemania 0845',
        'comuna': 'TEMUCO',
        'telefonoContacto': '+56991234567',
        'horaCierre': '21:00',
        'horarioHabitualRetiro': {'inicio': '19:00', 'fin': '20:15'},
      },
      'aceptaTerminos': true,
    });
  });

  test('ubica los errores del servidor en su campo con el texto de la SRS', () {
    const campos = [
      'rutComercial',
      'local.direccion',
      'local.horarioHabitualRetiro.inicio',
      'local.horarioHabitualRetiro.fin',
    ];
    expect(
      campoDelServidor(
        const ErrorApi(
          409,
          'RUT_YA_REGISTRADO',
          'RUT con cuenta existente',
          campos: ['rutComercial'],
        ),
        campos,
      ),
      ('rutComercial', 'Este RUT ya tiene una cuenta.'),
    );
    expect(
      campoDelServidor(
        const ErrorApi(
          422,
          'VENTANA_INVALIDA',
          'x',
          campos: ['local.horarioHabitualRetiro'],
        ),
        campos,
      )!.$1,
      'local.horarioHabitualRetiro.fin',
    );
    expect(
      campoDelServidor(
        const ErrorApi(
          400,
          'VALIDACION_ESQUEMA',
          'Revisa los campos enviados.',
          campos: ['rutComercial'],
        ),
        campos,
        textos400: {'rutComercial': 'Formato'},
      ),
      ('rutComercial', 'Formato'),
    );
    expect(
      campoDelServidor(
        const ErrorApi(500, 'ERROR_INTERNO', 'x', campos: ['rutComercial']),
        campos,
      ),
      isNull,
    );
    expect(
      textoError(const ErrorApi(0, 'SIN_CONEXION', 'Sin conexión')),
      'Sin conexión.',
    );
  });

  test('ayuda: recorrido pedido, del rol o del vecino (RF-32 A1)', () {
    expect(Recorrido.elegir(null, null), Recorrido.vecino);
    expect(Recorrido.elegir(null, 'COMERCIANTE'), Recorrido.comercio);
    expect(Recorrido.elegir('vecino', 'COMERCIANTE'), Recorrido.vecino);
    expect(Recorrido.elegir('otro', null), Recorrido.vecino);
  });
}
