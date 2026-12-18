import 'dart:async';

import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/finanzas.dart';
import '../../../services/cliente.dart';
import '../../../services/finanzas.dart';
import '../../../services/formato.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../piezas_dinero.dart';

/// "1 bolsa" o "3 bolsas".
String bolsas(int n) => n == 1 ? '1 bolsa' : '$n bolsas';

/// Semana del resumen: "30 nov al 6 dic".
String semana(ResumenSemanal r) =>
    '${diaMes(r.semanaInicio)} al ${diaMes(r.semanaFin)}';

/// Sin ventas ni liberaciones en la semana (RF-12 A1).
bool semanaVacia(ResumenSemanal r) =>
    r.ingresos == 0 &&
    r.vendidas == 0 &&
    r.retiradas == 0 &&
    r.noRetiradas == 0;

/// Lunes de la semana a consultar según la dirección (?semana=AAAA-MM-DD).
/// Null es la semana en curso: sin fecha, fecha inválida o futura.
String? semanaPedida(String? semana, DateTime ahora) {
  final lunes = semana == null ? null : lunesDe(semana);
  if (lunes == null) return null;
  final actual = lunesDe(fechaChile(ahora))!;
  return lunes.compareTo(actual) < 0 ? lunes : null;
}

/// Resumen semanal del comercio (RF-12, P-11): ingresos liberados de lunes
/// a domingo y los retiros pendientes de hoy. Con [semana], "2026-11-23",
/// muestra una semana pasada.
class PaginaResumen extends StatefulWidget {
  const PaginaResumen({super.key, required this.cliente, this.semana});
  final Cliente cliente;
  final String? semana;
  @override
  State<PaginaResumen> createState() => _PaginaResumenState();
}

class _PaginaResumenState extends State<PaginaResumen> {
  ResumenSemanal? resumen;
  ErrorApi? error;
  bool cargando = true;
  Timer? reloj;
  int turno = 0;

  /// Lunes de la semana pasada que se mira; null, la semana en curso.
  String? get lunes => semanaPedida(widget.semana, clock.now());

  @override
  void initState() {
    super.initState();
    cargar();
    // RNF-06: los retiros de hoy se actualizan cada 30 s.
    reloj = Timer.periodic(
      const Duration(seconds: 30),
      (_) => cargar(silencioso: true),
    );
  }

  @override
  void didUpdateWidget(PaginaResumen anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.semana != widget.semana) {
      resumen = null;
      cargar();
    }
  }

  /// Va a la semana que empieza el lunes [destino]; null, la en curso.
  void irA(String? destino) => context.go(
    Uri(
      path: '/comercio/resumen',
      queryParameters: destino == null ? null : {'semana': destino},
    ).toString(),
  );

  Future<void> cargar({bool silencioso = false}) async {
    final mio = ++turno;
    if (!silencioso) {
      setState(() {
        cargando = true;
        error = null;
      });
    }
    try {
      final datos = await widget.cliente.obtenerResumenSemanal(fecha: lunes);
      if (mio != turno) return;
      if (mounted) {
        setState(() {
          resumen = datos;
          error = null;
        });
      }
    } catch (fallo) {
      if (mounted && mio == turno && (!silencioso || resumen == null)) {
        setState(() => error = comoErrorApi(fallo));
      }
    } finally {
      if (mounted && mio == turno) setState(() => cargando = false);
    }
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = resumen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Titulo('Resumen semanal', tamano: tamanoTitulo(context)),
        const Bajada(
          'Tus ventas de lunes a domingo y los retiros de hoy. Se actualiza '
          'cada 30 segundos mientras tienes esta página abierta.',
        ),
        const SizedBox(height: 24),
        Acciones(
          children: [
            Boton(
              'Crear una bolsa',
              icono: Lucide.plus,
              alPulsar: () => context.go('/comercio/bolsas/nueva'),
            ),
            Boton(
              'Ver bolsas',
              icono: Lucide.shoppingBag,
              variante: Variante.claro,
              alPulsar: () => context.go('/comercio/bolsas'),
            ),
            Boton(
              'Productos guardados',
              icono: Lucide.package,
              variante: Variante.claro,
              alPulsar: () => context.go('/comercio/productos'),
            ),
          ],
        ),
        const SizedBox(height: 32),
        _semanas(r),
        const SizedBox(height: 24),
        EstadoCarga(
          cargando: cargando && r == null,
          error: error,
          reintentar: cargar,
          child: r == null ? const SizedBox.shrink() : _contenido(r),
        ),
      ],
    );
  }

  /// Semana consultada y paso a la anterior o, en una pasada, a la
  /// siguiente, sin llegar al futuro.
  Widget _semanas(ResumenSemanal? r) {
    final pasada = lunes;
    final actual = lunesDe(fechaChile(clock.now()))!;
    final desde = pasada ?? actual;
    final siguiente = pasada == null ? null : sumarDias(pasada, 7);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            r == null
                ? (pasada == null ? 'Esta semana' : 'Semana pasada')
                : pasada == null
                ? 'Esta semana: del ${semana(r)}'
                : 'Semana del ${semana(r)}',
            style: letra(tamano: 18, peso: 650, color: verdeOscuro),
          ),
        ),
        const SizedBox(height: 12),
        Acciones(
          children: [
            Boton(
              'Semana anterior',
              icono: Lucide.arrowLeft,
              variante: Variante.claro,
              alPulsar: () => irA(sumarDias(desde, -7)),
            ),
            if (siguiente != null) ...[
              Boton(
                'Semana siguiente',
                iconoFinal: Lucide.arrowRight,
                variante: Variante.claro,
                alPulsar: () => irA(siguiente == actual ? null : siguiente),
              ),
              Boton(
                'Volver a esta semana',
                variante: Variante.claro,
                alPulsar: () => irA(null),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _contenido(ResumenSemanal r) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (semanaVacia(r)) ...[
        Semantics(
          liveRegion: true,
          child: Text(
            lunes == null
                ? 'Esta semana aún no tienes ventas. Publica una bolsa para '
                      'empezar.'
                : 'Esa semana no tuviste ventas.',
            style: letra(color: textoSuave, alto: 1.6),
          ),
        ),
        const SizedBox(height: 20),
      ],
      CuadriculaCifras([
        Cifra(
          'Ingresos de la semana',
          pesos(r.ingresos),
          'Liberados a tu saldo: retiros al 100 % y no retiros al 70 %.',
          oscura: true,
        ),
        Cifra('Bolsas vendidas', '${r.vendidas}', 'Pagadas en la semana.'),
        Cifra('Retiradas', '${r.retiradas}', 'Entregadas en tu local.'),
        Cifra(
          'No retiradas',
          '${r.noRetiradas}',
          'El vecino no llegó antes del límite.',
        ),
      ]),
      const SizedBox(height: 32),
      TarjetaSeccion(
        titulo: 'De dónde vienen tus ingresos',
        children: [
          Dato('Retiros validados', [
            '${r.retiros} · ${pesos(r.montoRetiros)} liberados',
          ]),
          Dato('No retiros compensados', [
            '${r.compensaciones} · 70 % de '
                '${pesos(r.montoPedidosNoRetirados)} = '
                '${pesos(r.montoCompensaciones)}',
          ]),
        ],
      ),
      const SizedBox(height: 40),
      Titulo('Retiros pendientes de hoy', tamano: 24, nivel: 2),
      const SizedBox(height: 8),
      Text(
        'Pedidos pagados que se retiran hoy, por hora de inicio.',
        style: letra(color: textoSuave, alto: 1.6),
      ),
      const SizedBox(height: 20),
      if (r.pendientesHoy.isEmpty)
        Text(
          'No tienes retiros pendientes hoy.',
          style: letra(color: textoSuave, alto: 1.6),
        )
      else
        for (final p in r.pendientesHoy) ...[
          _FilaPendiente(p),
          const SizedBox(height: 12),
        ],
    ],
  );
}

class _FilaPendiente extends StatelessWidget {
  const _FilaPendiente(this.p);
  final PedidoPendiente p;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(maxWidth: 780),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radio),
    ),
    child: Wrap(
      spacing: 20,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${hora(p.ventana.inicio)}–${hora(p.ventana.fin)} · '
                'límite ${hora(p.ventana.limiteRetiro)}',
                style: letra(tamano: 18, peso: 650, color: verdeOscuro),
              ),
              const SizedBox(height: 4),
              Text(
                '${p.vecinoNombre} · ${bolsas(p.cantidadBolsas)} · '
                '${pesos(p.total)}',
                style: letra(alto: 1.5),
              ),
              Text(
                'Pedido ${p.numeroPedido}',
                style: letra(tamano: 15, color: textoSuave, alto: 1.5),
              ),
            ],
          ),
        ),
        Boton(
          'Validar retiro',
          etiqueta: 'Validar retiro del pedido ${p.numeroPedido}',
          icono: Lucide.qrCode,
          variante: Variante.claro,
          alPulsar: () => context.go('/comercio/validar'),
        ),
      ],
    ),
  );
}
