import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/compra.dart';
import '../../../models/pedido.dart';
import '../../../models/plantilla.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/compra.dart';
import '../../../services/formato.dart';
import '../../../widgets/accion_movil.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/icono_categoria.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'cuenta_regresiva.dart';
import 'reglas_compra.dart';

/// "PASO 1 DE 2" de la compra (IU-04).
class Paso extends StatelessWidget {
  const Paso(this.numero, {super.key});
  final int numero;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      'PASO $numero DE 2',
      semanticsLabel: 'Paso $numero de 2',
      style: letra(tamano: 14, peso: 700, color: cafe, alto: 1.5),
    ),
  );
}

/// Carrito (RF-20, P-04): bolsas retenidas con su cuenta regresiva. Un
/// pedido por comercio; cada uno se paga por separado.
class PaginaCarrito extends StatefulWidget {
  const PaginaCarrito({super.key, required this.cliente});
  final Cliente cliente;
  @override
  State<PaginaCarrito> createState() => _PaginaCarritoState();
}

class _PaginaCarritoState extends State<PaginaCarrito> {
  Carrito? datos;
  ErrorApi? error;
  bool cargando = true, ocupado = false, confirmarVaciar = false;
  Duration desfase = Duration.zero;

  /// Aviso general y errores junto a cada pedido (IU-08).
  String? aviso, errorVaciar;
  final errores = <String, String>{};
  int turno = 0;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  void _mostrar(Carrito c) {
    datos = c;
    desfase = c.horaServidor.difference(clock.now());
  }

  Future<void> cargar({bool enSilencio = false}) async {
    final mio = ++turno;
    if (!enSilencio) {
      setState(() {
        cargando = true;
        error = null;
      });
    }
    try {
      final c = await widget.cliente.obtenerCarrito();
      if (mounted && mio == turno) setState(() => _mostrar(c));
    } catch (fallo) {
      if (mounted && mio == turno && !enSilencio) {
        setState(() => error = comoErrorApi(fallo));
      }
    } finally {
      if (mounted && mio == turno) setState(() => cargando = false);
    }
  }

  /// Se acabó el tiempo de un pedido: el backend ya no lo muestra.
  void vencio() {
    setState(
      () => aviso =
          'Se acabó el tiempo para pagar y las bolsas volvieron a la venta.',
    );
    cargar(enSilencio: true);
  }

  Future<void> quitar(Pedido p, ItemPedido item) async {
    if (ocupado) return;
    setState(() {
      ocupado = true;
      errores.remove(p.pedidoId);
      aviso = null;
    });
    try {
      final c = await widget.cliente.quitarDelCarrito(item.itemId);
      if (mounted) {
        setState(() {
          _mostrar(c);
          aviso = 'Quitaste ${item.nombre} del carrito.';
        });
      }
    } catch (fallo) {
      if (mounted) {
        setState(
          () => errores[p.pedidoId] = mensajeCompra(comoErrorApi(fallo)),
        );
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> vaciar() async {
    if (ocupado) return;
    setState(() {
      ocupado = true;
      errorVaciar = null;
    });
    try {
      await widget.cliente.vaciarCarrito();
      if (!mounted) return;
      setState(() {
        confirmarVaciar = false;
        aviso = 'Vaciaste el carrito. Las bolsas volvieron a la venta.';
      });
      await cargar(enSilencio: true);
    } catch (fallo) {
      if (mounted) {
        setState(() => errorVaciar = mensajeCompra(comoErrorApi(fallo)));
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = datos;
    final fija = AccionMovil.disponible(context);
    return AccionMovil.fijar(
      context,
      accion:
          fija &&
              !cargando &&
              error == null &&
              c != null &&
              c.pedidos.isNotEmpty
          ? Boton(
              'Ir a pagar',
              ancho: true,
              iconoFinal: Lucide.arrowRight,
              alPulsar: ocupado ? null : () => _elegirPedido(c.pedidos),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Paso(1),
          if (!fija) Titulo('Tu carrito', tamano: tamanoTitulo(context)),
          const Bajada(
            'Tus bolsas quedan guardadas por 10 minutos como máximo. Págalas '
            'antes de que se acabe el tiempo.',
          ),
          const SizedBox(height: 28),
          Semantics(
            liveRegion: true,
            child: aviso == null
                ? const SizedBox(width: double.infinity)
                : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: verdeSuave,
                      borderRadius: BorderRadius.circular(radio),
                    ),
                    child: Text(
                      aviso!,
                      style: letra(color: verdeOscuro, peso: 600, alto: 1.5),
                    ),
                  ),
          ),
          EstadoCarga(
            cargando: cargando,
            error: error,
            reintentar: cargar,
            child: c == null
                ? const SizedBox.shrink()
                : c.pedidos.isEmpty
                ? const _Vacio()
                : _lleno(c, mostrarAccion: !fija),
          ),
        ],
      ),
    );
  }

  Future<void> _elegirPedido(List<Pedido> pedidos) async {
    if (pedidos.length == 1) {
      context.go(rutaPago(pedidos.single.pedidoId));
      return;
    }
    final id = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: crema,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Titulo('Elige un pedido', tamano: 22, nivel: 2),
              for (final p in pedidos)
                ListTile(
                  title: Text(p.nombreComercial),
                  subtitle: Text(pesos(p.total)),
                  trailing: const Icon(Lucide.arrowRight),
                  onTap: () => Navigator.of(context).pop(p.pedidoId),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && id != null) context.go(rutaPago(id));
  }

  Widget _lleno(Carrito c, {required bool mostrarAccion}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        textoRetenidas(c.bolsasRetenidas, c.maxBolsasRetenidas),
        style: letra(peso: 650, alto: 1.6),
      ),
      const SizedBox(height: 16),
      for (final (i, p) in c.pedidos.indexed) ...[
        if (i > 0) const SizedBox(height: 24),
        _TarjetaCarrito(
          p,
          key: ValueKey(p.pedidoId),
          desfase: desfase,
          error: errores[p.pedidoId],
          ocupado: ocupado,
          quitar: (item) => quitar(p, item),
          vencio: vencio,
          mostrarAccion: mostrarAccion,
        ),
      ],
      const SizedBox(height: 32),
      if (confirmarVaciar)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: arena,
            borderRadius: BorderRadius.circular(radio),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  '¿Vaciar el carrito? Todas las bolsas volverán a la venta.',
                  style: letra(peso: 650, alto: 1.6),
                ),
              ),
              const SizedBox(height: 12),
              Acciones(
                children: [
                  Boton(
                    ocupado ? 'Vaciando…' : 'Sí, vaciar',
                    alPulsar: ocupado ? null : vaciar,
                  ),
                  Boton(
                    'No, mantener',
                    variante: Variante.claro,
                    alPulsar: ocupado
                        ? null
                        : () => setState(() => confirmarVaciar = false),
                  ),
                ],
              ),
              MensajeError(errorVaciar),
            ],
          ),
        )
      else
        Boton(
          'Vaciar carrito',
          variante: Variante.claro,
          icono: Lucide.trash2,
          alPulsar: ocupado
              ? null
              : () => setState(() {
                  confirmarVaciar = true;
                  errorVaciar = null;
                }),
        ),
    ],
  );
}

class _Vacio extends StatelessWidget {
  const _Vacio();
  @override
  Widget build(BuildContext context) => Container(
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
          'Tu carrito está vacío',
          tamano: 24,
          nivel: 2,
          alineacion: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Boton(
          'Descubrir bolsas',
          alPulsar: () => context.go('/vecino/descubrir'),
        ),
      ],
    ),
  );
}

/// Un pedido del carrito: comercio, retiro, bolsas, total y tiempo.
class _TarjetaCarrito extends StatelessWidget {
  const _TarjetaCarrito(
    this.pedido, {
    super.key,
    required this.desfase,
    required this.error,
    required this.ocupado,
    required this.quitar,
    required this.vencio,
    required this.mostrarAccion,
  });
  final Pedido pedido;
  final Duration desfase;
  final String? error;
  final bool ocupado, mostrarAccion;
  final void Function(ItemPedido) quitar;
  final VoidCallback vencio;
  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.6);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(angosto ? 20 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo(p.nombreComercial, tamano: 22, nivel: 2),
          Text('Pedido ${p.numeroPedido}', style: suave),
          const SizedBox(height: 16),
          DatosRetiro(p),
          const SizedBox(height: 20),
          Semantics(
            container: true,
            label: 'Bolsas',
            explicitChildNodes: true,
            child: Column(
              children: [
                for (final (i, item) in p.items.indexed) ...[
                  if (i > 0) const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: MergeSemantics(
                          child: Row(
                            children: [
                              IconoCategoria(item.categoria),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.nombre, style: letra(alto: 1.6)),
                                    Text(
                                      categorias[item.categoria] ??
                                          item.categoria,
                                      style: suave,
                                    ),
                                    Text(
                                      pesos(item.precioRemate),
                                      style: letra(peso: 650, alto: 1.6),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        style: estiloBoton(
                          alto: 44,
                          peso: 400,
                          relleno: const EdgeInsets.symmetric(horizontal: 12),
                          decoracion: TextDecoration.underline,
                        ),
                        onPressed: ocupado ? null : () => quitar(item),
                        child: Text(
                          'Quitar',
                          semanticsLabel: 'Quitar ${item.nombre}',
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          MensajeError(error),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 20),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: borde)),
            ),
            child: Wrap(
              spacing: 24,
              runSpacing: 16,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Total', style: suave),
                      Text(
                        pesos(p.total),
                        style: letra(tamano: 22, peso: 700, alto: 1.4),
                      ),
                    ],
                  ),
                ),
                if (p.retencionExpiraEn != null)
                  Retencion(
                    hasta: p.retencionExpiraEn!,
                    desfase: desfase,
                    alTerminar: vencio,
                  ),
                if (mostrarAccion)
                  Boton(
                    'Ir a pagar',
                    etiqueta: 'Ir a pagar el pedido de ${p.nombreComercial}',
                    iconoFinal: Lucide.arrowRight,
                    alPulsar: () => context.go(rutaPago(p.pedidoId)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dirección, horario y límite de retiro de un pedido.
class DatosRetiro extends StatelessWidget {
  const DatosRetiro(this.pedido, {super.key});
  final Pedido pedido;
  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.6);
    Widget dato(IconData icono, String valor) => MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(icono, size: 18, color: textoSuave),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(valor, style: suave)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dato(Lucide.mapPin, '${p.direccion}, ${comunas[p.comuna] ?? p.comuna}'),
        const SizedBox(height: 6),
        dato(
          Lucide.clock,
          'Retiro ${ventanaRetiro(p.inicio, p.fin)} · '
          'hasta las ${hora(p.limiteRetiro)}',
        ),
      ],
    );
  }
}
