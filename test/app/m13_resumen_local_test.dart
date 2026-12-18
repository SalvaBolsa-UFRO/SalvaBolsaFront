import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/screens/comercio/resumen/resumen.dart';
import 'package:salvabolsa/screens/comercio/saldo/saldo.dart';
import 'package:salvabolsa/services/formato.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';
import 'package:salvabolsa/widgets/iconos.dart';

import '../apoyo/api_dinero.dart';
import 'm12_dinero_test.dart' show abrir, boton, enfocado, escribir;
import 'm4_pantallas_test.dart' as m4 show abrir;
import 'm4_pantallas_test.dart' show pulsar;
import 'm7_paridad_pantallas_test.dart' show direccion;

Future<void> elegir(WidgetTester t, int i, String opcion) async {
  await pulsar(t, find.byType(DropdownButtonFormField<String>).at(i));
  // La lista muestra unas 6 opciones: se desplaza hasta la pedida.
  final menu = find.byType(Scrollable).last;
  await t.scrollUntilVisible(
    find.descendant(of: menu, matching: find.text(opcion)),
    100,
    scrollable: menu,
  );
  await pulsar(t, find.text(opcion).last);
}

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('resumen: cifras de la semana, retiros de hoy y accesos', (
    t,
  ) async {
    await abrir(t, '/comercio/resumen');
    expect(find.text('Resumen semanal'), findsWidgets);
    expect(find.text('Esta semana: del 30 nov al 6 dic'), findsOneWidget);
    expect(find.text('\$5.433'), findsOneWidget);
    expect(find.text('1 · \$2.990 liberados'), findsOneWidget);
    expect(find.text('1 · 70 % de \$3.490 = \$2.443'), findsOneWidget);
    expect(find.text('19:00–20:15 · límite 20:30'), findsOneWidget);
    expect(find.text('Camila R. · 2 bolsas · \$5.980'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Validar retiro del pedido P-20261204-0184'),
      findsOneWidget,
    );
    await pulsar(t, boton('Validar retiro').last);
    expect(direccion(t).path, '/comercio/validar');
  });

  for (final (texto, ruta) in [
    ('Crear una bolsa', '/comercio/bolsas/nueva'),
    ('Ver bolsas', '/comercio/bolsas'),
    ('Productos guardados', '/comercio/productos'),
  ]) {
    testWidgets('resumen: "$texto" lleva a $ruta', (t) async {
      await abrir(t, '/comercio/resumen', ancho: 390);
      await pulsar(t, boton(texto));
      expect(direccion(t).path, ruta);
    });
  }

  testWidgets('resumen: semana vacía', (t) async {
    final api = ApiDinero()
      ..resumen = {
        ...resumenFalso(),
        'ingresosBrutosLiberados': 0,
        'retirosValidados': {'cantidad': 0, 'montoLiberado': 0},
        'compensacionesNoRetiro': {
          'cantidad': 0,
          'montoPedidos': 0,
          'montoLiberado': 0,
        },
        'bolsasVendidas': 0,
        'bolsasRetiradas': 0,
        'bolsasNoRetiradas': 0,
        'retirosPendientesHoy': [],
      };
    await abrir(t, '/comercio/resumen', api: api);
    expect(find.textContaining('aún no tienes ventas'), findsOneWidget);
    expect(find.text('\$0'), findsOneWidget);
    expect(find.text('No tienes retiros pendientes hoy.'), findsOneWidget);
  });

  testWidgets('resumen: error con reintentar', (t) async {
    final caida = ApiDinero()..resumen = null;
    await abrir(t, '/comercio/resumen', api: caida);
    expect(find.text('Ocurrió un error inesperado.'), findsOneWidget);
    caida.resumen = resumenFalso();
    await pulsar(t, boton('Reintentar'));
    expect(find.text('\$5.433'), findsOneWidget);
  });

  testWidgets('saldo: movimientos con signo, estado y páginas', (t) async {
    final api = ApiDinero();
    api.movimientos.addAll([
      movimientoFalso(
        1,
        tipo: 'TRANSFERENCIA',
        monto: -7433,
        estado: 'EN_TRANSFERENCIA',
        conPedido: false,
      ),
      for (var i = 2; i <= 25; i++) movimientoFalso(i),
    ]);
    await abrir(t, '/comercio/saldo', api: api);
    expect(find.text('Movimientos'), findsOneWidget);
    expect(find.text('Transferencia a tu cuenta'), findsOneWidget);
    expect(find.text('-\$7.433'), findsOneWidget);
    expect(find.text('+\$2.990'), findsNWidgets(19));
    expect(find.text('4 dic 2026, 19:31 · Pedido P-20261204-0002'), findsOne);
    expect(find.text('Página 1 de 2'), findsOneWidget);
    await pulsar(t, boton('Siguiente'));
    expect(direccion(t).toString(), '/comercio/saldo?movimientos=2');
    expect(find.text('Página 2 de 2'), findsOneWidget);
    expect(find.text('+\$2.990'), findsNWidgets(5));
    expect(api.pedidos.last.url.queryParameters, containsPair('page', '1'));
    await pulsar(t, boton('Anterior'));
    expect(direccion(t).toString(), '/comercio/saldo');
  });

  testWidgets('saldo: sin movimientos muestra un estado vacío', (t) async {
    await abrir(t, '/comercio/saldo');
    expect(find.textContaining('Aún no tienes movimientos'), findsOneWidget);
  });

  testWidgets('perfil del local: ve y edita sus datos, con horas a elegir', (
    t,
  ) async {
    final api = await abrir(t, '/comercio/local');
    expect(find.text('Panadería Los Aromos'), findsOneWidget);
    expect(find.text('Av. Alemania 0845, Temuco'), findsOneWidget);
    expect(find.text('+56 9 9123 4567'), findsOneWidget);
    expect(find.text('19:00–20:15'), findsOneWidget);
    expect(find.text('Cuenta corriente ****4821'), findsOneWidget);

    await pulsar(t, boton('Editar datos'));
    expect(enfocado(0), isTrue);
    // Sin cambios no se envía nada.
    await pulsar(t, boton('Guardar cambios'));
    expect(api.cambiosLocal, isEmpty);
    expect(find.text('No había cambios que guardar.'), findsOneWidget);

    await pulsar(t, boton('Editar datos'));
    await escribir(t, 0, '');
    await escribir(t, 2, '2123');
    await pulsar(t, boton('Guardar cambios'));
    expect(find.text('Escribe el nombre del comercio.'), findsOneWidget);
    expect(enfocado(0), isTrue);
    expect(api.cambiosLocal, isEmpty);

    await escribir(t, 0, 'Panadería Los Aromos 2');
    await escribir(t, 2, '987654321');
    // Horas: cierre 20:00 borra el fin 20:15, que ya no cabe.
    await elegir(t, 1, '20:00');
    await elegir(t, 3, '19:45');
    await pulsar(t, boton('Guardar cambios'));
    expect(api.cambiosLocal.single, {
      'nombreComercial': 'Panadería Los Aromos 2',
      'telefonoContacto': '+56987654321',
      'horaCierre': '20:00',
      'horarioHabitualRetiro': {'inicio': '19:00', 'fin': '19:45'},
    });
    expect(find.text('Datos del local guardados.'), findsOneWidget);
    expect(find.text('Panadería Los Aromos 2'), findsOneWidget);
    expect(find.text('19:00–19:45'), findsOneWidget);
  });

  testWidgets(
    'perfil: conserva los minutos y descarta las horas incompatibles',
    (t) async {
      final api = ApiDinero();
      api.perfil['horaCierre'] = '20:10';
      api.perfil['horarioHabitualRetiro'] = {'inicio': '19:35', 'fin': '20:05'};
      await abrir(t, '/comercio/local', api: api, ancho: 390);
      await pulsar(t, boton('Editar datos'));
      expect(find.text('19:35'), findsOneWidget);
      expect(find.text('20:05'), findsOneWidget);
      await elegir(t, 2, '20:00');
      await elegir(t, 3, '20:10');
      await elegir(t, 1, '19:45');
      expect(find.text('Horario habitual de retiro: hasta'), findsNothing);
      await pulsar(t, boton('Guardar cambios'));
      expect(api.cambiosLocal, isEmpty);
      expect(find.text('Elige desde qué hora se retira.'), findsOneWidget);
      await elegir(t, 2, '19:30');
      await elegir(t, 3, '19:45');
      await pulsar(t, boton('Guardar cambios'));
      expect(api.cambiosLocal.single['horarioHabitualRetiro'], {
        'inicio': '19:30',
        'fin': '19:45',
      });
    },
  );

  testWidgets('perfil del local: rechazos del servidor junto al campo', (
    t,
  ) async {
    final api = ApiDinero()..pendientesDeRetiro = true;
    await abrir(t, '/comercio/local', api: api, ancho: 390);
    await pulsar(t, boton('Editar datos'));
    await elegir(t, 1, '21:30');
    await pulsar(t, boton('Guardar cambios'));
    expect(find.text(errorRestringidoTexto), findsOneWidget);
    expect(
      find.text('Hay operaciones pendientes que impiden estos cambios.'),
      findsOneWidget,
    );
    expect(api.perfil['horaCierre'], '21:00');

    api.pendientesDeRetiro = false;
    await elegir(t, 1, '21:00');
    await escribir(t, 1, 'Calle Falsa 123');
    await pulsar(t, boton('Guardar cambios'));
    expect(
      find.text(
        'No pudimos ubicar la dirección. Corrígela e inténtalo de nuevo.',
      ),
      findsOneWidget,
    );
    expect(enfocado(1), isTrue);
    await pulsar(t, boton('Cancelar'));
    expect(find.text('Av. Alemania 0845, Temuco'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('el vecino ve el carrito en el encabezado', (t) async {
    await m4.abrir(t, '/vecino/perfil', 'VECINO');
    final carrito = find.bySemanticsLabel('Carrito');
    expect(carrito, findsOneWidget);
    final boton = find.ancestor(
      of: find.byIcon(Lucide.shoppingCart),
      matching: find.byType(TextButton),
    );
    expect(t.getSize(boton).height, greaterThanOrEqualTo(44));
    await pulsar(t, carrito);
    expect(direccion(t).path, '/vecino/carrito');
  });

  testWidgets('el comercio no ve el carrito', (t) async {
    await abrir(t, '/comercio/resumen');
    expect(find.bySemanticsLabel('Carrito'), findsNothing);
  });

  group('semanas del resumen', () {
    final ahora = DateTime.parse('2026-12-04T15:00:00Z'); // viernes en Chile
    test('lunes de un día y días inválidos', () {
      expect(lunesDe('2026-12-04'), '2026-11-30');
      expect(lunesDe('2026-11-30'), '2026-11-30');
      expect(lunesDe('2026-12-06'), '2026-11-30');
      expect(lunesDe('2026-02-30'), isNull);
      expect(lunesDe('ayer'), isNull);
      expect(sumarDias('2026-11-30', -7), '2026-11-23');
      expect(sumarDias('2026-12-28', 7), '2027-01-04');
    });
    test('la semana en curso o futura se consulta sin fecha', () {
      expect(semanaPedida(null, ahora), isNull);
      expect(semanaPedida('2026-12-02', ahora), isNull);
      expect(semanaPedida('2026-12-09', ahora), isNull);
      expect(semanaPedida('2026-11-25', ahora), '2026-11-23');
    });
    test('el domingo de noche en Chile sigue siendo la misma semana', () {
      // Domingo 6 dic 23:30 en Chile = lunes 7 dic 02:30 UTC.
      final domingo = DateTime.parse('2026-12-07T02:30:00Z');
      expect(lunesDe(fechaChile(domingo)), '2026-11-30');
    });
  });

  List<Uri> resumenes(ApiDinero api) => [
    for (final r in api.pedidos)
      if (r.url.path.endsWith('/finanzas/resumen-semanal')) r.url,
  ];

  testWidgets('resumen: semana anterior, siguiente y vuelta sin futuro', (
    t,
  ) async {
    final actual = lunesDe(fechaChile(DateTime.now()))!;
    final anterior = sumarDias(actual, -7);
    final api = ApiDinero();
    await abrir(t, '/comercio/resumen', api: api);
    expect(resumenes(api).last.queryParameters, isEmpty);
    expect(boton('Semana siguiente'), findsNothing);
    expect(boton('Volver a esta semana'), findsNothing);

    await pulsar(t, boton('Semana anterior'));
    expect(direccion(t).queryParameters, {'semana': anterior});
    expect(resumenes(api).last.queryParameters, {'fecha': anterior});
    expect(find.text('Semana del 30 nov al 6 dic'), findsOneWidget);

    await pulsar(t, boton('Semana anterior'));
    final dosAtras = sumarDias(actual, -14);
    expect(resumenes(api).last.queryParameters, {'fecha': dosAtras});
    await pulsar(t, boton('Semana siguiente'));
    expect(resumenes(api).last.queryParameters, {'fecha': anterior});

    // Desde la semana anterior, "siguiente" es la en curso: sin fecha.
    await pulsar(t, boton('Semana siguiente'));
    expect(direccion(t).queryParameters, isEmpty);
    expect(resumenes(api).last.queryParameters, isEmpty);
    expect(boton('Semana siguiente'), findsNothing);

    await pulsar(t, boton('Semana anterior'));
    await pulsar(t, boton('Volver a esta semana'));
    expect(direccion(t).queryParameters, isEmpty);
    expect(resumenes(api).last.queryParameters, isEmpty);
  });

  testWidgets('resumen: la semana pasada de la dirección se conserva', (
    t,
  ) async {
    final actual = lunesDe(fechaChile(DateTime.now()))!;
    final anterior = sumarDias(actual, -7);
    final api = ApiDinero();
    await abrir(t, '/comercio/resumen?semana=$anterior', api: api);
    expect(resumenes(api).single.queryParameters, {'fecha': anterior});
    expect(boton('Volver a esta semana'), findsOneWidget);
  });

  testWidgets('resumen: una semana futura en la dirección es la en curso', (
    t,
  ) async {
    final actual = lunesDe(fechaChile(DateTime.now()))!;
    final futura = ApiDinero();
    await abrir(
      t,
      '/comercio/resumen?semana=${sumarDias(actual, 7)}',
      api: futura,
    );
    expect(resumenes(futura).last.queryParameters, isEmpty);
    expect(boton('Semana siguiente'), findsNothing);
  });

  testWidgets('resumen: los botones de semana miden 44 px a 390 px', (t) async {
    final actual = lunesDe(fechaChile(DateTime.now()))!;
    await abrir(
      t,
      '/comercio/resumen?semana=${sumarDias(actual, -7)}',
      ancho: 390,
    );
    for (final texto in [
      'Semana anterior',
      'Semana siguiente',
      'Volver a esta semana',
    ]) {
      expect(
        t.getSize(boton(texto)).height,
        greaterThanOrEqualTo(44),
        reason: texto,
      );
    }
  });

  group('filtro de movimientos', () {
    test('lee la dirección y descarta lo que no sirve', () {
      expect(
        FiltroMovimientos.leer({
          'tipo': 'VENTA',
          'desde': '2026-12-01',
          'hasta': '2026-12-03',
        }),
        const FiltroMovimientos(
          tipo: 'VENTA',
          desde: '2026-12-01',
          hasta: '2026-12-03',
        ),
      );
      expect(
        FiltroMovimientos.leer({'tipo': 'OTRO', 'desde': '2026-02-30'}).vacio,
        isTrue,
      );
      // "Hasta" antes de "desde" no se usa.
      expect(
        FiltroMovimientos.leer({'desde': '2026-12-03', 'hasta': '2026-12-01'}),
        const FiltroMovimientos(desde: '2026-12-03'),
      );
      expect(
        rutaSaldoEn(
          movimientos: 1,
          filtro: const FiltroMovimientos(tipo: 'VENTA'),
        ),
        '/comercio/saldo?movimientos=2&tipo=VENTA',
      );
    });
  });

  List<Uri> listas(ApiDinero api) => [
    for (final r in api.pedidos)
      if (r.url.path.endsWith('/finanzas/movimientos')) r.url,
  ];

  ApiDinero conMovimientos() => ApiDinero()
    ..movimientos.addAll([
      for (var i = 1; i <= 25; i++) movimientoFalso(i),
      movimientoFalso(26, tipo: 'VENTA', fecha: '2026-12-01T10:00:00-03:00'),
    ]);

  testWidgets('saldo: filtrar por tipo vuelve a la página 1', (t) async {
    final api = conMovimientos();
    await abrir(t, '/comercio/saldo?movimientos=2', api: api);
    expect(listas(api).last.queryParameters['page'], '1');

    await elegir(t, 0, 'Venta');
    expect(direccion(t).toString(), '/comercio/saldo?tipo=VENTA');
    final consulta = listas(api).last.queryParameters;
    expect(consulta['tipo'], 'VENTA');
    expect(consulta['page'], '0');
    expect(find.text('Venta'), findsWidgets);
    expect(find.text(r'+$2.990'), findsOneWidget);

    await elegir(t, 0, 'Todos');
    expect(direccion(t).toString(), '/comercio/saldo');
    expect(listas(api).last.queryParameters.containsKey('tipo'), isFalse);
  });

  testWidgets('saldo: filtros de fecha en la dirección y con calendario', (
    t,
  ) async {
    final api = conMovimientos();
    await abrir(
      t,
      '/comercio/saldo?desde=2026-12-01&hasta=2026-12-01',
      api: api,
    );
    var consulta = listas(api).last.queryParameters;
    expect(consulta['desde'], '2026-12-01');
    expect(consulta['hasta'], '2026-12-01');
    expect(find.text('1 dic 2026'), findsNWidgets(2));
    expect(find.text(r'+$2.990'), findsOneWidget);
  });

  testWidgets('saldo: "hasta" se elige en el calendario, sin escribir', (
    t,
  ) async {
    final api = conMovimientos();
    await abrir(t, '/comercio/saldo?movimientos=2&desde=2026-12-01', api: api);
    expect(find.text('1 dic 2026'), findsOneWidget);

    // El calendario se abre sin campo para escribir; Aceptar deja hoy.
    await pulsar(t, boton('Cualquier fecha'));
    expect(find.text('Movimientos hasta'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await pulsar(
      t,
      find.byWidgetPredicate(
        (w) => w is Text && w.data?.toLowerCase() == 'aceptar',
      ),
    );
    final hoy = fechaChile(DateTime.now());
    final consulta = listas(api).last.queryParameters;
    expect(consulta['hasta'], hoy);
    expect(consulta['desde'], '2026-12-01');
    expect(consulta['page'], '0');
    expect(direccion(t).queryParameters, {'desde': '2026-12-01', 'hasta': hoy});

    await pulsar(t, boton('Quitar filtros'));
    expect(direccion(t).toString(), '/comercio/saldo');
    expect(find.text('Cualquier fecha'), findsNWidgets(2));
  });

  testWidgets('saldo: sin resultados con filtros lo dice', (t) async {
    await abrir(t, '/comercio/saldo?tipo=TRANSFERENCIA', api: conMovimientos());
    expect(find.text('No hay movimientos con estos filtros.'), findsOneWidget);
  });
}

const errorRestringidoTexto =
    'No puedes cambiarlo con pedidos pendientes de retiro o con un retiro '
    'de fondos en curso.';
