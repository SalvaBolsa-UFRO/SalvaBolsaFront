import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/pedido.dart';
import '../../../services/cliente.dart';
import '../../../services/pedidos.dart';
import '../../../widgets/formulario.dart';
import '../../comercio/piezas_dinero.dart' show TarjetaSeccion;
import '../../../widgets/iconos.dart';
import '../../../widgets/paginacion.dart';
import '../../../widgets/piezas.dart';
import '../../../models/compra.dart';
import 'credencial.dart';
import 'reglas_rescates.dart';
import 'tarjeta_pedido.dart';

/// Cada cuánto se actualizan los pedidos activos (RNF-06).
const actualizarCada = Duration(seconds: 30);

/// Mis rescates (RF-23, #41): pedidos activos e historial. Los filtros
/// viven en la dirección: se conservan al recargar o al volver atrás.
class PaginaRescates extends StatefulWidget {
  const PaginaRescates({
    super.key,
    required this.cliente,
    required this.filtros,
  });
  final Cliente cliente;
  final Filtros filtros;
  @override
  State<PaginaRescates> createState() => _PaginaRescatesState();
}

class _PaginaRescatesState extends State<PaginaRescates>
    with WidgetsBindingObserver {
  PaginaPedidos? datos;
  ErrorApi? error;

  /// Credenciales guardadas que se ofrecen cuando no hay conexión.
  Map<String, Credencial> guardadas = const {};
  bool cargando = true;
  int turno = 0;
  Timer? reloj;
  bool visible = true;

  Filtros get filtros => widget.filtros;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cargar();
  }

  @override
  void didUpdateWidget(PaginaRescates anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.filtros != filtros) cargar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Solo se actualiza con la página a la vista; al volver, de inmediato.
    final ahora =
        estado != AppLifecycleState.hidden &&
        estado != AppLifecycleState.paused &&
        estado != AppLifecycleState.detached;
    if (ahora == visible) return;
    visible = ahora;
    if (visible) {
      cargar(enSilencio: true);
    } else {
      reloj?.cancel();
    }
  }

  // Si se pide dos veces seguidas, solo cuenta la última respuesta. En
  // silencio no muestra "Cargando…" ni borra lo que ya se ve.
  Future<void> cargar({bool enSilencio = false}) async {
    reloj?.cancel();
    final mio = ++turno;
    if (!enSilencio) {
      setState(() {
        cargando = true;
        error = null;
      });
    }
    try {
      final pagina = await widget.cliente.listarPedidos(
        filtros.grupo,
        filtros.pagina,
        estado: filtros.estado,
      );
      if (mounted && mio == turno) {
        setState(() {
          datos = pagina;
          error = null;
        });
      }
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      final copias = sinRed(e) ? await credencialesVigentes() : null;
      if (mounted && mio == turno && !enSilencio) {
        setState(() {
          error = e;
          guardadas = copias ?? const {};
        });
      }
    } finally {
      if (mounted && mio == turno) {
        setState(() => cargando = false);
        _programar();
      }
    }
  }

  void _programar() {
    reloj?.cancel();
    if (!visible || filtros.grupo != GrupoPedidos.activos) return;
    reloj = Timer(actualizarCada, () => cargar(enSilencio: true));
  }

  @override
  void dispose() {
    reloj?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = datos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Titulo('Mis rescates', tamano: tamanoTitulo(context)),
        const Bajada(
          'Revisa los pedidos que tienes pendientes y los anteriores.',
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Pestanas(filtros.grupo),
              if (filtros.grupo == GrupoPedidos.historial)
                _FiltroEstado(filtros),
            ],
          ),
        ),
        const SizedBox(height: 28),
        if (error != null && guardadas.isNotEmpty) ...[
          _Guardadas(guardadas),
          const SizedBox(height: 28),
        ],
        EstadoCarga(
          cargando: cargando,
          error: error,
          reintentar: cargar,
          child: d == null
              ? const SizedBox.shrink()
              : d.items.isEmpty
              ? _vacio(d)
              : Column(
                  children: [
                    for (final (i, p) in d.items.indexed) ...[
                      if (i > 0) const SizedBox(height: 24),
                      TarjetaPedido(p, key: ValueKey(p.pedidoId)),
                    ],
                    Paginacion(
                      pagina: filtros.pagina,
                      total: d.totalPaginas,
                      ir: (n) => direccionRescates(
                        Filtros(
                          filtros.grupo,
                          estado: filtros.estado,
                          pagina: n,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _vacio(PaginaPedidos d) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
    decoration: BoxDecoration(
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      children: [
        const Icon(Lucide.shoppingBag, size: 36, color: verde),
        const SizedBox(height: 16),
        Titulo(
          textoVacio(filtros, d.totalItems),
          tamano: 24,
          nivel: 2,
          alineacion: TextAlign.center,
        ),
        const SizedBox(height: 16),
        if (d.totalItems > 0)
          Boton(
            'Ir a la primera página',
            variante: Variante.claro,
            alPulsar: () => context.go(
              direccionRescates(Filtros(filtros.grupo, estado: filtros.estado)),
            ),
          )
        else
          Boton(
            'Descubrir otra bolsa',
            alPulsar: () => context.go('/vecino/descubrir'),
          ),
      ],
    ),
  );
}

/// Activos o Historial, como dos pestañas redondas.
class _Pestanas extends StatelessWidget {
  const _Pestanas(this.grupo);
  final GrupoPedidos grupo;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Tipo de pedidos',
    explicitChildNodes: true,
    child: Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (g, nombre) in [
          (GrupoPedidos.activos, 'Activos'),
          (GrupoPedidos.historial, 'Historial'),
        ])
          Semantics(
            selected: g == grupo,
            child: TextButton(
              style: estiloBoton(
                alto: 44,
                peso: g == grupo ? 650 : 400,
                fondo: g == grupo ? verde : Colors.white,
                fondoEncima: g == grupo ? verde : arena,
                color: g == grupo ? Colors.white : texto,
                linea: g == grupo ? verde : borde,
                radioBorde: 999,
                relleno: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 8,
                ),
              ),
              onPressed: () => context.go(direccionRescates(Filtros(g))),
              child: Text(nombre),
            ),
          ),
      ],
    ),
  );
}

/// Lista de estados del historial.
class _FiltroEstado extends StatelessWidget {
  const _FiltroEstado(this.filtros);
  final Filtros filtros;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Estado', style: letra(alto: 1.6)),
        const SizedBox(width: 12),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: CampoLista<String>(
              // Al volver atrás la lista muestra el estado de la dirección.
              key: ValueKey(filtros.estado),
              valor: filtros.estado ?? '',
              opciones: {'': 'Todos', ...estadosHistorial},
              alCambiar: (estado) => context.go(
                direccionRescates(
                  Filtros(
                    GrupoPedidos.historial,
                    estado: estado.isEmpty ? null : estado,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Sin conexión: las credenciales guardadas que aún sirven (RNF-16).
class _Guardadas extends StatelessWidget {
  const _Guardadas(this.guardadas);
  final Map<String, Credencial> guardadas;
  @override
  Widget build(BuildContext context) => TarjetaSeccion(
    titulo: 'Credenciales guardadas',
    children: [
      Text(
        'Sin conexión puedes mostrar en el local estas credenciales.',
        style: letra(color: textoSuave, alto: 1.6),
      ),
      for (final MapEntry(key: id, value: c) in guardadas.entries) ...[
        const SizedBox(height: 16),
        Boton(
          'Ver credencial del pedido ${c.numeroPedido}',
          variante: Variante.claro,
          icono: Lucide.ticket,
          alPulsar: () => context.go('/vecino/rescates/$id/credencial'),
        ),
      ],
    ],
  );
}
