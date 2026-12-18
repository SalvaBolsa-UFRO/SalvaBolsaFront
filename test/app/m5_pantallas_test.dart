import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salvabolsa/screens/vecino/rescates/rescates.dart';
import 'package:salvabolsa/services/sesion/almacen.dart';

import '../apoyo/api_falsa.dart';
import 'm4_pantallas_test.dart' show abrir, ir, pulsar;

const rutaPedidos = '/vecinos/me/pedidos';

/// Filtros de la última consulta de pedidos.
Map<String, String> consulta(ApiFalsa api) => api.pedidos
    .lastWhere((r) => r.url.path.replaceFirst('/api/v1', '') == rutaPedidos)
    .url
    .queryParameters;

Map<String, dynamic> reembolso(String motivo, int monto, String estado) => {
  'reembolsoId': 'r$monto',
  'motivo': motivo,
  'monto': monto,
  'estado': estado,
  if (estado == 'COMPLETADO') 'completadoEn': '2026-09-24T21:05:00-03:00',
  'medio': 'MEDIO_PAGO_ORIGINAL',
  'solicitadoEn': '2026-09-24T21:00:00-03:00',
  'intentos': 1,
};

ApiFalsa conPedidos() => ApiFalsa()
  ..rescates.addAll([
    pedidoFalso(
      'a1',
      'RESERVADA',
      retencionExpiraEn: DateTime.now().add(const Duration(minutes: 9)),
    ),
    pedidoFalso(
      'a2',
      'CONFIRMADA',
      comercio: 'Frutería Sur',
      precios: [2990, 3500],
    ),
    pedidoFalso(
      'h1',
      'EXPIRADA_NO_SHOW',
      reembolsos: [reembolso('NO_RETIRO_30', 897, 'COMPLETADO')],
    ),
    pedidoFalso(
      'h2',
      'CANCELADA_REEMBOLSADA',
      reembolsos: [reembolso('PAGO_TARDIO_100', 2990, 'REINTENTANDO')],
    ),
    pedidoFalso('h3', 'ANULADA'),
    pedidoFalso('h4', 'RETIRADA'),
  ]);

void main() {
  setUp(() => guardarAcceso(null));

  testWidgets('activos: carrito con cuenta regresiva y credencial', (t) async {
    final api = await abrir(t, '/vecino/rescates', 'VECINO', api: conPedidos());
    expect(find.text('Mis rescates'), findsWidgets);
    expect(find.text('En carrito'), findsOneWidget);
    expect(find.text('Pagado · Pendiente de retiro'), findsOneWidget);
    expect(find.text('Retirado'), findsNothing);
    expect(find.text('Por pagar'), findsOneWidget);
    expect(find.text(r'$6.490'), findsOneWidget);
    expect(find.text('Pedido P-20260924-a1 · 24 sep'), findsOneWidget);
    expect(find.text('24 sep, 19:00–20:15'), findsNWidgets(2));
    expect(find.text('Retiro hasta las 20:30'), findsNWidgets(2));
    expect(find.text('Av. Alemania 0845, Temuco'), findsNWidgets(2));
    final reloj = find.textContaining(RegExp(r'Tiempo para pagar: 0[89]:\d\d'));
    expect(reloj, findsOneWidget);
    // La cuenta regresiva no se anuncia cada segundo.
    expect(t.getSemantics(reloj), isNot(matchesSemantics(isLiveRegion: true)));
    expect(api.contar('GET', rutaPedidos), 1);
    expect(consulta(api), {'grupo': 'ACTIVOS', 'page': '0', 'size': '10'});

    // Una sola credencial: la del pedido pagado.
    expect(find.text('Ver credencial de retiro'), findsOneWidget);
    await pulsar(t, find.text('Ver credencial de retiro'));
    expect(find.text('Credencial de retiro'), findsWidgets);
    expect(find.text('Código de respaldo'), findsOneWidget);
    expect(find.text('482913'), findsOneWidget);
    expect(api.contar('GET', '/vecinos/me/pedidos/a2/credencial'), 1);
  });

  testWidgets('se actualiza cada 30 s mientras la página está a la vista', (
    t,
  ) async {
    final api = await abrir(t, '/vecino/rescates', 'VECINO', api: conPedidos());
    api.rescates[0] = pedidoFalso('a1', 'ANULADA');
    await t.pump(const Duration(seconds: 29));
    expect(api.contar('GET', rutaPedidos), 1);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(api.contar('GET', rutaPedidos), 2);
    expect(find.text('En carrito'), findsNothing);
    // Sin "Cargando…" al actualizar.
    expect(find.text('Cargando…'), findsNothing);

    // Oculta: no pide. Al volver, pide de inmediato.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await t.pump(const Duration(seconds: 90));
    expect(api.contar('GET', rutaPedidos), 2);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(api.contar('GET', rutaPedidos), 3);

    // Una falla al actualizar no borra lo que se ve.
    api.fallo = {'estado': 500, 'mensaje': 'Falla interna'};
    await t.pump(actualizarCada);
    await t.pumpAndSettle();
    expect(find.text('Falla interna'), findsNothing);
    expect(find.text('Pagado · Pendiente de retiro'), findsOneWidget);
  });

  testWidgets('historial: reembolsos, filtro por estado y sin actualizar', (
    t,
  ) async {
    final api = await abrir(t, '/vecino/rescates', 'VECINO', api: conPedidos());
    await pulsar(t, find.text('Historial'));
    expect(consulta(api)['grupo'], 'HISTORIAL');
    // RF-23: un No retirado de $2.990 muestra un reembolso de $897.
    expect(find.text(r'Reembolso (30 %): $897'), findsOneWidget);
    expect(
      find.text('Devuelto el 24 sep, al medio de pago original.'),
      findsOneWidget,
    );
    expect(find.text(r'Reembolso (100 %): $2.990'), findsOneWidget);
    expect(
      find.text('Devolución en proceso, al medio de pago original.'),
      findsOneWidget,
    );
    expect(find.text('Sin cobro'), findsOneWidget);
    expect(find.text('Ver credencial de retiro'), findsNothing);
    expect(find.textContaining('Tiempo para pagar'), findsNothing);

    // El historial no se vuelve a pedir solo.
    final antes = api.contar('GET', rutaPedidos);
    await t.pump(const Duration(seconds: 60));
    expect(api.contar('GET', rutaPedidos), antes);

    await pulsar(t, find.text('Todos'));
    await pulsar(t, find.text('Anulado').last);
    expect(consulta(api)['estado'], 'ANULADA');
    expect(find.text('Sin cobro'), findsOneWidget);
    expect(find.text('No retirado'), findsNothing);

    // Al volver a Activos se quita el filtro.
    await pulsar(t, find.text('Activos'));
    expect(consulta(api).containsKey('estado'), false);
    expect(find.text('Estado'), findsNothing);
  });

  testWidgets('páginas de 10 y página fuera de rango', (t) async {
    final api = ApiFalsa()
      ..rescates.addAll([
        for (var i = 1; i <= 12; i++) pedidoFalso('r$i', 'RETIRADA'),
      ]);
    await abrir(t, '/vecino/rescates?ver=historial', 'VECINO', api: api);
    expect(find.text('Página 1 de 2'), findsOneWidget);
    expect(find.text('Anterior'), findsNothing);
    await pulsar(t, find.text('Siguiente'));
    expect(consulta(api)['page'], '1');
    expect(find.text('Página 2 de 2'), findsOneWidget);
    expect(find.text('Pedido P-20260924-r11 · 24 sep'), findsOneWidget);
    expect(find.text('Siguiente'), findsNothing);

    ir(t, '/vecino/rescates?ver=historial&pagina=7');
    await t.pumpAndSettle();
    expect(find.text('No hay pedidos en esta página'), findsOneWidget);
    await pulsar(t, find.text('Ir a la primera página'));
    expect(find.text('Página 1 de 2'), findsOneWidget);
  });

  testWidgets('sin pedidos ofrece descubrir otra bolsa', (t) async {
    await abrir(t, '/vecino/rescates', 'VECINO');
    expect(find.text('No tienes pedidos activos'), findsOneWidget);
    await pulsar(t, find.text('Descubrir otra bolsa'));
    expect(find.text('Descubre bolsas cerca de ti'), findsOneWidget);
  });

  testWidgets('cuenta regresiva vencida se anuncia', (t) async {
    final api = ApiFalsa()
      ..rescates.add(
        pedidoFalso(
          'a1',
          'RESERVADA',
          retencionExpiraEn: DateTime.now().add(const Duration(seconds: -1)),
        ),
      );
    await abrir(t, '/vecino/rescates', 'VECINO', api: api);
    final fin = find.text('Se acabó el tiempo para pagar.');
    expect(fin, findsOneWidget);
    expect(t.getSemantics(fin), matchesSemantics(isLiveRegion: true));
  });

  testWidgets('error del servidor se puede reintentar', (t) async {
    final api = conPedidos()
      ..fallo = {'estado': 500, 'mensaje': 'Falla interna'};
    await abrir(t, '/vecino/rescates', 'VECINO', api: api);
    expect(find.text('Falla interna'), findsOneWidget);
    api.fallo = null;
    await pulsar(t, find.text('Reintentar'));
    expect(find.text('En carrito'), findsOneWidget);
  });

  testWidgets('un comercio no puede ver Mis rescates', (t) async {
    final api = await abrir(t, '/vecino/rescates', 'COMERCIANTE');
    expect(find.text('No puedes ver esta página'), findsWidgets);
    expect(api.contar('GET', rutaPedidos), 0);
  });
}
