import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/app/aplicacion.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/perfil_vecino.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/services/sesion/sesion.dart';

import '../apoyo/api_falsa.dart';
import '../sesion_cliente_test.dart' show tokenPrueba;

Future<ApiFalsa> abrir(
  WidgetTester t,
  String ruta,
  String rol, {
  ApiFalsa? api,
}) async {
  t.view.physicalSize = const Size(1280, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final falsa = api ?? ApiFalsa();
  guardarAcceso(tokenPrueba(rol, 600));
  await t.pumpWidget(Aplicacion(inicial: ruta, transporte: falsa.cliente));
  await t.pumpAndSettle();
  return falsa;
}

void ir(WidgetTester t, String ruta) =>
    GoRouter.of(t.element(find.byType(Scaffold).first)).go(ruta);

Future<void> pulsar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder campo(int i) => find.byType(TextField).at(i);

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('productos: crear, ver, editar y archivar', (t) async {
    final api = await abrir(t, '/comercio/productos', 'COMERCIANTE');
    expect(find.text('No tienes productos activos'), findsOneWidget);

    await pulsar(t, find.text('Agregar producto'));
    // Guardar vacío muestra los errores y no llama al backend.
    await pulsar(t, find.text('Guardar producto').last);
    expect(find.text('Escribe un nombre.'), findsOneWidget);
    expect(find.text('Elige una categoría.'), findsOneWidget);
    expect(api.contar('POST', '/comercios/me/plantillas'), 0);

    await t.enterText(campo(0), 'Bolsa de pan');
    await pulsar(t, find.text('Panadería y pastelería'));
    await t.enterText(campo(1), 'Marraquetas y hallullas del día');
    await pulsar(t, find.text('Gluten'));
    await t.enterText(campo(2), '4.500');
    await t.pumpAndSettle();
    expect(find.text('Escribe un nombre.'), findsNothing);
    expect(find.text('12 de 60 caracteres'), findsOneWidget);

    // Doble clic: un solo producto.
    final guardar = find.text('Guardar producto').last;
    await t.ensureVisible(guardar);
    await t.tap(guardar);
    await t.tap(guardar, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(api.contar('POST', '/comercios/me/plantillas'), 1);
    expect(find.text('Producto guardado.'), findsOneWidget);
    expect(find.text('Bolsa de pan'), findsOneWidget);
    expect(find.text(r'$4.500'), findsOneWidget);
    expect(find.text('4 dic 2026, 14:05'), findsNWidgets(2));

    await pulsar(t, find.text('Editar'));
    expect(find.text('Editar producto'), findsOneWidget);
    await t.enterText(campo(2), '5000');
    await pulsar(t, find.text('Guardar producto').last);
    expect(find.text('Cambios guardados.'), findsOneWidget);
    expect(find.text(r'$5.000'), findsOneWidget);
    expect(api.plantillas['p1']!['valorReferencia'], 5000);

    await pulsar(t, find.text('Archivar'));
    expect(find.text('¿Archivar este producto?'), findsOneWidget);
    await pulsar(t, find.text('Sí, archivar'));
    expect(find.text('Producto archivado.'), findsOneWidget);
    expect(find.text('No tienes productos activos'), findsOneWidget);

    await pulsar(t, find.text('Mostrar también los archivados'));
    expect(find.text('Archivado'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);

    // El aviso se borra al ir a otra página.
    ir(t, '/comercio/productos/p1');
    await t.pumpAndSettle();
    expect(find.text('Producto archivado.'), findsNothing);
    expect(
      find.text('Está archivado: no se puede editar ni usar en bolsas nuevas.'),
      findsOneWidget,
    );
    expect(find.text('Archivar'), findsNothing);
  });

  testWidgets('producto ajeno o inexistente: mismo mensaje', (t) async {
    await abrir(t, '/comercio/productos/otro', 'COMERCIANTE');
    expect(find.text('No encontramos este producto'), findsOneWidget);
    ir(t, '/comercio/productos/otro/editar');
    await t.pumpAndSettle();
    expect(find.text('No encontramos este producto'), findsOneWidget);
  });

  testWidgets('editar uno que se archivó en otra pestaña muestra el 409', (
    t,
  ) async {
    final api = ApiFalsa()
      ..plantillas['p1'] = {
        'plantillaId': 'p1',
        'nombre': 'Pan',
        'categoria': 'LACTEOS',
        'descripcionContenido': 'Leche',
        'alergenos': ['LECHE_LACTOSA'],
        'valorReferencia': 3000,
        'archivada': false,
        'creadaEn': '2026-12-04T17:05:00Z',
        'actualizadaEn': '2026-12-04T17:05:00Z',
      };
    await abrir(t, '/comercio/productos/p1/editar', 'COMERCIANTE', api: api);
    api.plantillas['p1']!['archivada'] = true;
    await pulsar(t, find.text('Guardar producto').last);
    expect(find.text('La plantilla está archivada.'), findsOneWidget);
    expect(find.text('Guardar producto'), findsWidgets);
  });

  testWidgets('error del servidor y sin conexión se pueden reintentar', (
    t,
  ) async {
    final api = ApiFalsa()..fallo = {'estado': 500, 'mensaje': 'Falla interna'};
    await abrir(t, '/comercio/productos', 'COMERCIANTE', api: api);
    expect(find.text('Falla interna'), findsOneWidget);
    api.fallo = null;
    await pulsar(t, find.text('Reintentar'));
    expect(find.text('No tienes productos activos'), findsOneWidget);
  });

  testWidgets('perfil: datos, ahorro y edición con la zona al día', (t) async {
    final api = await abrir(t, '/vecino/perfil', 'VECINO');
    expect(find.text('Camila Rojas'), findsWidgets);
    expect(find.text('+56 9 1234 5678'), findsOneWidget);
    expect(find.text(r'$15.990'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('30 minutos antes'), findsOneWidget);
    // El menú y la página piden el perfil una sola vez.
    expect(api.contar('GET', '/vecinos/me'), 1);

    await pulsar(t, find.text('Editar datos personales'));
    await t.enterText(campo(1), '12');
    await pulsar(t, find.text('Guardar cambios'));
    expect(
      find.text('Escribe un celular chileno. Ejemplo: 9 1234 5678.'),
      findsOneWidget,
    );
    expect(api.contar('PATCH', '/vecinos/me'), 0);

    await t.enterText(campo(1), '9 8765 4321');
    await t.enterText(campo(3), 'Pueblo Nuevo');
    await pulsar(t, find.text('Guardar cambios'));
    expect(find.text('Cambios guardados.'), findsOneWidget);
    final patch = api.pedidos.lastWhere((r) => r.method == 'PATCH');
    expect(patch.body, '{"telefono":"+56987654321","barrio":"Pueblo Nuevo"}');
    // Página y menú muestran la zona nueva sin volver a pedirla.
    expect(find.text('Pueblo Nuevo, Temuco'), findsWidgets);
    expect(api.contar('GET', '/vecinos/me'), 1);

    // Sin cambios vuelve sin llamar al backend.
    await pulsar(t, find.text('Editar datos personales'));
    await pulsar(t, find.text('Guardar cambios'));
    expect(find.text('No había cambios por guardar.'), findsOneWidget);
    expect(api.contar('PATCH', '/vecinos/me'), 1);
  });

  testWidgets('preferencias: minutos no habilitados muestran el 422', (
    t,
  ) async {
    final api = await abrir(t, '/vecino/perfil/preferencias', 'VECINO');
    api.minutosHabilitados.remove(60);
    await pulsar(t, find.text('30 minutos antes'));
    await pulsar(t, find.text('60 minutos antes').last);
    await pulsar(t, find.text('Correo electrónico'));
    await pulsar(t, find.text('Guardar cambios'));
    expect(find.text('Elige al menos una forma de avisarte.'), findsOneWidget);
    expect(api.contar('PATCH', '/vecinos/me'), 0);

    await pulsar(t, find.text('Mensaje de texto (SMS)'));
    await pulsar(t, find.text('Guardar cambios'));
    expect(find.text('Esa anticipación no está disponible.'), findsOneWidget);
  });

  test('al cambiar de cuenta no queda el perfil anterior', () async {
    final api = ApiFalsa();
    final sesion = Sesion();
    final perfil = PerfilVecino(Cliente(sesion, api.cliente, direccion: ''));
    sesion.entrar(tokenPrueba('VECINO', 600));
    await perfil.cargar();
    expect(perfil.perfil!.barrio, 'Barrio Uno');

    api.perfiles['VECINO']!['barrio'] = 'Barrio Dos';
    sesion.entrar(tokenPrueba('VECINO', 900));
    expect(perfil.perfil, isNull);
    await perfil.cargar();
    expect(perfil.perfil!.barrio, 'Barrio Dos');

    // Si la respuesta llega después de salir, no se muestra.
    final pendiente = perfil.cargar(forzar: true);
    sesion.cerrar();
    await pendiente;
    expect(perfil.perfil, isNull);
    perfil.dispose();
    sesion.dispose();
  });
}
