// Reglas que probaba la web anterior (Vue) y que faltaban en Flutter (M7).
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salvabolsa/app/rutas.dart';
import 'package:salvabolsa/models/plantilla.dart';
import 'package:salvabolsa/models/vecino.dart';
import 'package:salvabolsa/screens/comercio/productos/validacion.dart';
import 'package:salvabolsa/screens/vecino/perfil/validacion_perfil.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/formato.dart';
import 'package:salvabolsa/services/perfil_vecino.dart';
import 'package:salvabolsa/services/plantillas.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';
import 'package:salvabolsa/widgets/marco.dart';

import 'sesion_cliente_test.dart' show tokenPrueba;

http.Response json(Object? cuerpo, [int estado = 200]) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const perfil = Perfil(
  usuarioId: 'a1',
  nombre: 'Camila Rojas',
  email: 'camila@example.com',
  telefono: '+56912345678',
  comuna: 'TEMUCO',
  barrio: 'Pueblo Nuevo',
  preferencias: Preferencias(30, ['PUSH', 'EMAIL']),
);

Map<String, dynamic> perfilJson(String nombre) => {
  'usuarioId': 'a1',
  'nombre': nombre,
  'email': 'camila@example.com',
  'telefono': '+56912345678',
  'comuna': 'TEMUCO',
  'barrio': 'Pueblo Nuevo',
  'preferencias': {
    'anticipacionRecordatorioMin': 30,
    'canales': ['PUSH', 'EMAIL'],
  },
};

const plantillaJson = {
  'plantillaId': 'a1',
  'nombre': 'Bolsa de pan',
  'categoria': 'PANADERIA_PASTELERIA',
  'descripcionContenido': 'Marraquetas',
  'alergenos': ['GLUTEN'],
  'valorReferencia': 9500,
  'archivada': false,
  'creadaEn': '2026-12-04T17:05:00Z',
  'actualizadaEn': '2026-12-04T17:05:00Z',
};

void main() {
  late Sesion sesion;
  setUp(() {
    guardarAcceso(null);
    sesion = Sesion();
  });
  tearDown(() => sesion.dispose());

  Cliente conRespuesta(FutureOr<http.Response> Function(http.Request) f) =>
      Cliente(
        sesion,
        MockClient((r) async => f(r)),
        direccion: 'http://api/api/v1',
      );

  group('cliente HTTP', () {
    test('conserva el estado, el código y el mensaje del backend', () async {
      final cliente = conRespuesta(
        (_) =>
            json({'code': 'NO_AUTENTICADO', 'message': 'Inicia sesión.'}, 401),
      );
      await expectLater(
        cliente.pedir('/vecinos/me'),
        throwsA(
          isA<ErrorApi>()
              .having((e) => e.estado, 'estado', 401)
              .having((e) => e.codigo, 'código', 'NO_AUTENTICADO')
              .having((e) => e.mensaje, 'mensaje', 'Inicia sesión.'),
        ),
      );
    });

    test('tolera errores que no vienen en JSON', () async {
      final cliente = conRespuesta(
        (_) => http.Response('Internal Server Error', 500),
      );
      await expectLater(
        cliente.pedir('/x'),
        throwsA(
          isA<ErrorApi>()
              .having((e) => e.estado, 'estado', 500)
              .having((e) => e.codigo, 'código', 'ERROR_DESCONOCIDO'),
        ),
      );
    });

    test('sin conexión responde estado 0 y SIN_CONEXION', () async {
      final cliente = conRespuesta(
        (_) => throw http.ClientException('Failed to fetch'),
      );
      await expectLater(
        cliente.pedir('/x'),
        throwsA(
          isA<ErrorApi>()
              .having((e) => e.estado, 'estado', 0)
              .having((e) => e.codigo, 'código', 'SIN_CONEXION'),
        ),
      );
    });

    test('acepta respuestas sin contenido', () async {
      final cliente = conRespuesta((_) => http.Response('', 204));
      expect(await cliente.pedir('/x'), isNull);
    });

    for (final estado in [403, 404, 500]) {
      test('conserva la sesión si el backend responde $estado', () async {
        final token = tokenPrueba('VECINO', 600);
        sesion.entrar(token);
        final cliente = conRespuesta(
          (_) => json({'code': 'X', 'message': 'x'}, estado),
        );
        await expectLater(
          cliente.pedir('/vecinos/me'),
          throwsA(isA<ErrorApi>().having((e) => e.estado, 'estado', estado)),
        );
        expect(sesion.token, token);
      });
    }

    test('un 401 atrasado no cierra una sesión nueva', () async {
      sesion.entrar(tokenPrueba('VECINO', 600));
      final respuesta = Completer<http.Response>();
      final cliente = conRespuesta((_) => respuesta.future);
      final llamada = cliente.pedir('/vecinos/me');
      await Future<void>.delayed(Duration.zero);
      final nuevo = tokenPrueba('COMERCIANTE', 600);
      sesion.entrar(nuevo);
      respuesta.complete(json({'code': 'X', 'message': 'x'}, 401));
      await expectLater(
        llamada,
        throwsA(isA<ErrorApi>().having((e) => e.estado, 'estado', 401)),
      );
      expect(sesion.token, nuevo);
      expect(sesion.rol, 'COMERCIANTE');
    });
  });

  group('rutas y datos de cada llamada', () {
    late List<http.Request> pedidos;
    late Cliente cliente;
    setUp(() {
      pedidos = [];
      sesion.entrar(tokenPrueba('COMERCIANTE', 600));
      cliente = conRespuesta((r) {
        pedidos.add(r);
        final ruta = r.url.path;
        if (ruta.endsWith('/plantillas')) {
          return r.method == 'GET' ? json([]) : json(plantillaJson, 201);
        }
        if (ruta.endsWith('/metricas')) {
          return json({'bolsasRescatadas': 0, 'ahorroAcumulado': 0});
        }
        if (ruta.endsWith('/vecinos/me')) return json(perfilJson('Camila'));
        return json(plantillaJson);
      });
    });

    const datos = DatosPlantilla(
      nombre: 'Bolsa de pan',
      categoria: 'PANADERIA_PASTELERIA',
      descripcionContenido: 'Marraquetas',
      alergenos: ['GLUTEN'],
      valorReferencia: 9500,
    );
    final cuerpo = jsonEncode(datos.toJson());
    const base = '/api/v1/comercios/me/plantillas';

    for (final (caso, llamar, metodo, ruta, enviado) in [
      (
        'listar',
        (Cliente c) => c.listarPlantillas(incluirArchivadas: false),
        'GET',
        '$base?incluirArchivadas=false',
        '',
      ),
      (
        'listar con archivadas',
        (Cliente c) => c.listarPlantillas(incluirArchivadas: true),
        'GET',
        '$base?incluirArchivadas=true',
        '',
      ),
      ('ver', (Cliente c) => c.obtenerPlantilla('a1'), 'GET', '$base/a1', ''),
      ('crear', (Cliente c) => c.crearPlantilla(datos), 'POST', base, cuerpo),
      (
        'editar',
        (Cliente c) => c.editarPlantilla('a1', datos),
        'PUT',
        '$base/a1',
        cuerpo,
      ),
      (
        'archivar',
        (Cliente c) => c.archivarPlantilla('a1'),
        'POST',
        '$base/a1/archivar',
        '',
      ),
      (
        'ver con un id extraño',
        (Cliente c) => c.obtenerPlantilla('a/../b'),
        'GET',
        '$base/a%2F..%2Fb',
        '',
      ),
    ]) {
      test('$caso usa la ruta y los datos correctos', () async {
        await llamar(cliente);
        final r = pedidos.single;
        expect(r.method, metodo);
        expect(r.url.toString(), 'http://api$ruta');
        expect(r.body, enviado);
      });
    }

    test(
      'perfil y métricas del vecino usan la ruta y los datos correctos',
      () async {
        sesion.entrar(tokenPrueba('VECINO', 600));
        final perfilVecino = PerfilVecino(cliente);
        await perfilVecino.cargar();
        await perfilVecino.guardar({'barrio': ''});
        await perfilVecino.metricas();
        expect(
          [for (final r in pedidos) '${r.method} ${r.url.path} ${r.body}'],
          [
            'GET /api/v1/vecinos/me ',
            'PATCH /api/v1/vecinos/me {"barrio":""}',
            'GET /api/v1/vecinos/me/metricas ',
          ],
        );
        perfilVecino.dispose();
      },
    );
  });

  group('perfil compartido', () {
    test('muestra lo que devuelve el backend al editar', () async {
      sesion.entrar(tokenPrueba('VECINO', 600));
      final p = PerfilVecino(
        conRespuesta((_) => json(perfilJson('Camila R.'))),
      );
      await p.guardar({'nombre': 'Camila R.'});
      expect(p.perfil!.nombre, 'Camila R.');
      p.dispose();
    });

    test('una respuesta atrasada no se muestra en otra cuenta', () async {
      sesion.entrar(tokenPrueba('VECINO', 60));
      final respuesta = Completer<http.Response>();
      final p = PerfilVecino(conRespuesta((_) => respuesta.future));
      final espera = p.cargar();
      await Future<void>.delayed(Duration.zero);
      sesion.cerrar();
      sesion.entrar(tokenPrueba('VECINO', 120));
      respuesta.complete(json(perfilJson('Otra cuenta')));
      await espera;
      expect(p.perfil, isNull);
      p.dispose();
    });

    test('si falla al editar, conserva el perfil anterior', () async {
      sesion.entrar(tokenPrueba('VECINO', 600));
      var falla = false;
      final p = PerfilVecino(
        conRespuesta(
          (_) => falla
              ? json({'code': 'X', 'message': 'Falló'}, 500)
              : json(perfilJson('Camila')),
        ),
      );
      await p.cargar();
      falla = true;
      await expectLater(
        p.guardar({'nombre': 'Otro'}),
        throwsA(isA<ErrorApi>().having((e) => e.mensaje, 'mensaje', 'Falló')),
      );
      expect(p.perfil!.nombre, 'Camila');
      await p.cargar(forzar: true);
      expect(p.error?.mensaje, 'Falló');
      expect(p.perfil!.nombre, 'Camila');
      p.dispose();
    });
  });

  group('sesión', () {
    for (final rol in ['VECINO', 'COMERCIANTE']) {
      test('abre y cierra la sesión de $rol', () {
        final token = tokenPrueba(rol, 600);
        expect(sesion.entrar(token), isTrue);
        expect(sesion.rol, rol);
        expect(sesion.token, token);
        expect(leerAcceso(), token);
        sesion.cerrar();
        expect(sesion.token, isNull);
        expect(sesion.rol, isNull);
        expect(leerAcceso(), isNull);
      });
    }

    for (final (caso, token) in [
      ('con un rol desconocido', tokenPrueba('ADMIN', 600)),
      ('sin formato de token', 'hola'),
      ('vacío', ''),
    ]) {
      test('rechaza un acceso $caso', () {
        expect(sesion.entrar(token), isFalse);
        expect(sesion.token, isNull);
        expect(leerAcceso(), isNull);
      });
    }
  });

  group('rutas', () {
    test('cada opción del menú lleva a una página con título', () {
      for (final (texto, ruta, _) in [...vecinos, ...comercios]) {
        expect(paginas[ruta], isNotEmpty, reason: texto);
      }
    });

    test('los menús tienen las secciones de la especificación, en orden', () {
      expect(
        [for (final o in vecinos) o.$1],
        ['Descubre', 'Mis rescates', 'Perfil'],
      );
      expect(
        [for (final o in comercios) o.$1],
        [
          'Resumen',
          'Productos',
          'Bolsas',
          'Saldo',
          'Perfil del local',
          'Ayuda',
        ],
      );
    });

    test('las páginas públicas no piden cuenta', () {
      for (final ruta in [
        '/',
        '/entrar',
        '/ayuda',
        '/vecino/descubrir',
        '/vecino/descubrir/1',
        '/no-existe',
      ]) {
        expect(rolNecesario(ruta), isNull, reason: ruta);
      }
    });

    test('las páginas del perfil y de rescates son solo para vecinos', () {
      for (final ruta in [
        '/vecino/rescates',
        '/vecino/perfil',
        '/vecino/perfil/datos',
        '/vecino/perfil/preferencias',
      ]) {
        expect(rolNecesario(ruta), 'VECINO', reason: ruta);
      }
    });

    test('después de entrar, un vecino solo vuelve a sus páginas', () {
      expect(
        despuesDeEntrar('/vecino/perfil?dato=1', 'VECINO'),
        '/vecino/perfil?dato=1',
      );
      for (final volver in [
        '/comercio/local',
        '/no-existe',
        '//otro-sitio.cl',
        r'/\otro-sitio.cl',
        'https://otro-sitio.cl',
        null,
      ]) {
        expect(despuesDeEntrar(volver, 'VECINO'), descubrir, reason: volver);
      }
    });
  });

  group('formulario de perfil', () {
    Resultado datos({
      String? nombre,
      String? telefono,
      String? comuna,
      String? barrio,
      Perfil base = perfil,
    }) => validarDatos(
      nombre: nombre ?? base.nombre,
      telefono: telefono ?? base.telefono,
      comuna: comuna ?? base.comuna,
      barrio: barrio ?? base.barrio ?? '',
      perfil: base,
    );

    for (final (caso, resultado, esperado) in [
      ('sin cambios', datos(), <String, Object?>{}),
      (
        'el mismo celular con espacios',
        datos(telefono: '9 1234 5678'),
        <String, Object?>{},
      ),
      (
        'el nombre sin espacios sobrantes',
        datos(nombre: '  Camila R. '),
        {'nombre': 'Camila R.'},
      ),
      (
        'el celular',
        datos(telefono: '9 8765 4321'),
        {'telefono': '+56987654321'},
      ),
      (
        'la comuna',
        datos(comuna: 'PADRE_LAS_CASAS'),
        {'comuna': 'PADRE_LAS_CASAS'},
      ),
      ('el barrio borrado', datos(barrio: ' '), {'barrio': ''}),
    ]) {
      test('envía solo lo que cambió: $caso', () {
        expect(resultado.errores, isEmpty);
        expect(resultado.cambios, esperado);
      });
    }

    test('un vecino sin barrio no envía un barrio vacío', () {
      const sinBarrio = Perfil(
        usuarioId: 'a1',
        nombre: 'Camila Rojas',
        email: 'camila@example.com',
        telefono: '+56912345678',
        comuna: 'TEMUCO',
        preferencias: Preferencias(30, ['PUSH']),
      );
      expect(datos(base: sinBarrio).cambios, isEmpty);
    });

    for (final (campo, caso, resultado) in [
      ('nombre', 'solo espacios', datos(nombre: '   ')),
      ('nombre', '81 letras', datos(nombre: 'a' * 81)),
      ('telefono', 'vacío', datos(telefono: '')),
      ('telefono', 'sin el 9', datos(telefono: '12345678')),
      ('barrio', '81 letras', datos(barrio: 'a' * 81)),
    ]) {
      test('no envía datos con error en $campo: $caso', () {
        expect(resultado.errores.keys, [campo]);
        expect(resultado.cambios, isNull);
      });
    }

    test('acepta los largos máximos', () {
      expect(datos(nombre: '🥖' * 80, barrio: 'a' * 80).errores, isEmpty);
    });

    Resultado preferencias({int minutos = 30, List<String>? elegidos}) =>
        validarPreferencias(
          minutos: minutos,
          elegidos: elegidos ?? ['PUSH', 'EMAIL'],
          perfil: perfil,
        );
    Map<String, Object?> envio(int minutos, List<String> canales) => {
      'preferencias': {
        'anticipacionRecordatorioMin': minutos,
        'canales': canales,
      },
    };

    for (final (caso, resultado, esperado) in [
      ('sin cambios', preferencias(), <String, Object?>{}),
      (
        'los mismos canales en otro orden',
        preferencias(elegidos: ['EMAIL', 'PUSH']),
        <String, Object?>{},
      ),
      ('los minutos', preferencias(minutos: 60), envio(60, ['PUSH', 'EMAIL'])),
      (
        'un canal distinto',
        preferencias(elegidos: ['PUSH', 'SMS']),
        envio(30, ['PUSH', 'SMS']),
      ),
      ('un canal menos', preferencias(elegidos: ['SMS']), envio(30, ['SMS'])),
    ]) {
      test('preferencias: $caso', () {
        expect(resultado.errores, isEmpty);
        expect(resultado.cambios, esperado);
      });
    }

    test('pide al menos una forma de aviso', () {
      final r = preferencias(elegidos: []);
      expect(r.errores['canales'], isNotEmpty);
      expect(r.cambios, isNull);
    });

    test('ofrece también los minutos que ya tiene el vecino', () {
      expect(opcionesRecordatorio(30), [15, 30, 60]);
      expect(opcionesRecordatorio(45), [15, 30, 45, 60]);
    });
  });

  group('formulario de producto', () {
    FormularioProducto completo() => FormularioProducto(
      nombre: '  Bolsa de pan  ',
      categoria: 'PANADERIA_PASTELERIA',
      descripcion: ' Marraquetas ',
      alergenos: ['GLUTEN'],
      valor: '9.500',
    );

    for (final (campo, caso, cambiar) in [
      ('nombre', 'solo espacios', (FormularioProducto f) => f.nombre = '   '),
      ('nombre', '61 letras', (FormularioProducto f) => f.nombre = 'a' * 61),
      (
        'descripcion',
        '201 letras',
        (FormularioProducto f) => f.descripcion = 'a' * 201,
      ),
      ('categoria', 'sin elegir', (FormularioProducto f) => f.categoria = null),
      ('alergenos', 'sin marcar', (FormularioProducto f) => f.alergenos = []),
      ('valor', '0', (FormularioProducto f) => f.valor = '0'),
      ('valor', 'mil', (FormularioProducto f) => f.valor = 'mil'),
    ]) {
      test('rechaza solo $campo cuando está mal: $caso', () {
        final f = completo();
        cambiar(f);
        expect(validarProducto(f).errores.keys, [campo]);
      });
    }

    test('acepta los largos máximos', () {
      final f = completo()
        ..nombre = '🥖' * 60
        ..descripcion = 'a' * 200
        ..valor = '1';
      expect(validarProducto(f).errores, isEmpty);
    });

    test('quitar el único alérgeno deja la lista vacía', () {
      expect(alternarAlergeno(['GLUTEN'], 'GLUTEN'), isEmpty);
    });
  });

  group('formatos', () {
    for (final (texto, esperado) in [
      ('9500', 9500),
      ('9.500', 9500),
      (r' $ 1.250.000 ', 1250000),
      ('', null),
      ('9,5', null),
      ('9.5', null),
      ('95.00', null),
      ('-100', null),
      ('1e3', null),
      ('99999999999999999999', null),
    ]) {
      test('el monto "$texto" se lee como $esperado', () {
        expect(leerPesos(texto), esperado);
      });
    }

    for (final (texto, esperado) in [
      ('9 1234 5678', '+56912345678'),
      ('+56 9 1234 5678', '+56912345678'),
      ('56912345678', '+56912345678'),
      ('(9) 1234-5678', '+56912345678'),
      ('', null),
      ('912345', null),
      ('2 1234 5678', null),
      ('9123456789', null),
      ('+54 9 1234 5678', null),
      ('9 1234 567a', null),
    ]) {
      test('lee el celular "$texto"', () {
        expect(leerTelefono(texto), esperado);
      });
    }

    test('hora de Chile de un instante de octubre', () {
      expect(hora(DateTime.parse('2026-10-01T12:00:00Z')), '09:00');
      expect(
        fechaHora(DateTime.parse('2026-10-01T12:00:00Z')),
        '1 oct 2026, 09:00',
      );
    });

    test('iniciales con tilde y espacios repetidos', () {
      expect(iniciales(' Camila  Rojas Muñoz '), 'CR');
      expect(iniciales('élida'), 'É');
      expect(
        zona(barrio: 'Pueblo Nuevo', comuna: 'TEMUCO'),
        'Pueblo Nuevo, Temuco',
      );
    });
  });
}
