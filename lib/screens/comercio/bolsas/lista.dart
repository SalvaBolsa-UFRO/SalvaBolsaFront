import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/publicaciones.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/paginacion.dart';
import '../../../widgets/piezas.dart';
import '../productos/piezas_producto.dart' show IconoCategoria;
import 'despublicar.dart';
import 'piezas_bolsa.dart';
import 'validacion.dart';

/// Bolsas publicadas de un día (#20, RF-11): cantidades por estado, pedidos
/// por retirar, «Crear una similar» y «Despublicar».
class ListaBolsas extends StatefulWidget {
  const ListaBolsas({
    super.key,
    required this.cliente,
    required this.avisos,
    this.fecha,
    this.pagina = 0,
    this.reloj = DateTime.now,
  });
  final Cliente cliente;
  final Avisos avisos;

  /// "AAAA-MM-DD"; null es hoy.
  final String? fecha;
  final int pagina;
  final DateTime Function() reloj;
  @override
  State<ListaBolsas> createState() => _ListaBolsasState();
}

/// Dirección de la lista para un día y una página.
String rutaLista({String? fecha, int pagina = 0}) => Uri(
  path: bolsas,
  queryParameters: {'fecha': ?fecha, if (pagina > 0) 'pagina': '${pagina + 1}'},
).toString();

class _ListaBolsasState extends State<ListaBolsas> {
  PaginaPublicaciones? datos;
  ErrorApi? error;
  bool cargando = true;
  late final DateTime ahora = widget.reloj();

  /// Hoy y los seis días anteriores, para crear una similar de otro día.
  late final dias = {
    for (var i = 0; i < 7; i++)
      fechaChile(ahora.subtract(Duration(days: i))): i == 0
          ? 'Hoy'
          : i == 1
          ? 'Ayer'
          : diaMes(ahora.subtract(Duration(days: i))),
  };
  late final fecha = widget.fecha ?? fechaChile(ahora);

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final d = await widget.cliente.listarPublicaciones(
        fecha: fecha,
        pagina: widget.pagina,
      );
      if (mounted) setState(() => datos = d);
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  Future<void> despublicar(PublicacionComercio p) async {
    final d = await preguntarDespublicar(context, widget.cliente, p);
    if (d == null || !mounted) return;
    widget.avisos.mostrar(
      GoRouterState.of(context).uri.path,
      avisoDespublicadas(d),
    );
    cargar();
  }

  @override
  Widget build(BuildContext context) {
    final encabezado = [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo('Bolsas', tamano: tamanoTitulo(context)),
          const Bajada(
            'Revisa tus publicaciones, los pedidos por retirar y las bolsas '
            'que quedan.',
          ),
        ],
      ),
      Boton(
        'Crear una bolsa',
        icono: Lucide.plus,
        alPulsar: () => context.go(bolsaNueva),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (MediaQuery.sizeOf(context).width > 1000)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: encabezado[0]),
              const SizedBox(width: 32),
              encabezado[1],
            ],
          )
        else
          Wrap(runSpacing: 16, children: encabezado),
        const SizedBox(height: 24),
        Campo(
          nombre: 'Día de publicación',
          child: CampoLista<String>(
            valor: dias.containsKey(fecha) ? fecha : null,
            pista: fecha,
            opciones: dias,
            alCambiar: (v) => context.go(rutaLista(fecha: v)),
          ),
        ),
        const SizedBox(height: 24),
        EstadoCarga(
          cargando: cargando,
          error: error,
          reintentar: cargar,
          child: datos == null
              ? const SizedBox.shrink()
              : datos!.items.isEmpty
              ? _vacio()
              : Column(
                  children: [
                    for (final (i, p) in datos!.items.indexed) ...[
                      if (i > 0) const SizedBox(height: 24),
                      TarjetaPublicacion(p, despublicar: () => despublicar(p)),
                    ],
                    Paginacion(
                      // Paginacion cuenta desde 1; la lista, desde 0.
                      pagina: widget.pagina + 1,
                      total: datos!.totalPaginas,
                      ir: (n) => rutaLista(fecha: widget.fecha, pagina: n - 1),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _vacio() => Container(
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
          fecha == fechaChile(ahora)
              ? 'Hoy no has publicado bolsas'
              : 'Ese día no publicaste bolsas',
          tamano: 24,
          nivel: 2,
          alineacion: TextAlign.center,
        ),
        const Bajada('Publica una desde tus productos guardados.'),
        const SizedBox(height: 16),
        Boton('Crear una bolsa', alPulsar: () => context.go(bolsaNueva)),
      ],
    ),
  );
}

/// Una publicación con sus cantidades, pedidos y acciones.
class TarjetaPublicacion extends StatelessWidget {
  const TarjetaPublicacion(this.p, {super.key, required this.despublicar});
  final PublicacionComercio p;
  final VoidCallback despublicar;
  @override
  Widget build(BuildContext context) {
    final v = p.ventana;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconoCategoria(p.producto.categoria),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Titulo(p.producto.nombre, tamano: 20, nivel: 2, alto: 1.3),
                    Text(
                      categorias[p.producto.categoria] ?? p.producto.categoria,
                      style: letra(tamano: 15, color: textoSuave),
                    ),
                  ],
                ),
              ),
              EstadoVenta(p.ventaAbierta),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Retiro ${ventanaHoraria(v.inicio, v.fin)} · límite '
            '${hora(v.limiteRetiro)}',
            style: letra(alto: 1.6),
          ),
          Text(
            '${pesos(p.precio)} por bolsa · ${p.descuento} % de descuento',
            style: letra(alto: 1.6),
          ),
          const SizedBox(height: 12),
          Conteos(p.conteo),
          if (p.pedidos.isNotEmpty) ...[
            const SizedBox(height: 16),
            PedidosPorRetirar(p.pedidos),
          ],
          const SizedBox(height: 20),
          AccionesPublicacion(p, despublicar: despublicar, verDetalle: true),
        ],
      ),
    );
  }
}

/// «Venta abierta» hasta el fin exacto de la ventana (RF-08).
class EstadoVenta extends StatelessWidget {
  const EstadoVenta(this.abierta, {super.key});
  final bool abierta;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(
      color: abierta ? verdeSuave : arena,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      abierta ? 'Venta abierta' : 'Venta cerrada',
      style: letra(tamano: 14, color: abierta ? verdeOscuro : texto),
    ),
  );
}

/// Pedidos pagados con el nombre del vecino y «Validar retiro» (RF-11).
class PedidosPorRetirar extends StatelessWidget {
  const PedidosPorRetirar(this.pedidos, {super.key});
  final List<PedidoConfirmado> pedidos;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Por retirar', style: letra(peso: 650, alto: 1.6)),
      for (final p in pedidos)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: borde)),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${p.vecinoNombre} · ${nBolsas(p.cantidadBolsas)} · '
                '${p.numeroPedido}',
                style: letra(alto: 1.6),
              ),
              Boton(
                'Validar retiro',
                etiqueta: 'Validar retiro de ${p.vecinoNombre}',
                icono: Lucide.qrCode,
                variante: Variante.claro,
                alPulsar: () => context.go('/comercio/validar'),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Ver, crear una similar (RF-10) y despublicar; esta última solo si hay
/// bolsas disponibles (RF-11 A2).
class AccionesPublicacion extends StatelessWidget {
  const AccionesPublicacion(
    this.p, {
    super.key,
    required this.despublicar,
    this.verDetalle = false,
  });
  final PublicacionComercio p;
  final VoidCallback despublicar;
  final bool verDetalle;
  @override
  Widget build(BuildContext context) => Acciones(
    children: [
      if (verDetalle)
        Boton(
          'Ver detalle',
          etiqueta: 'Ver detalle de ${p.producto.nombre}',
          icono: Lucide.eye,
          alPulsar: () => context.go(rutaBolsa(p.publicacionId)),
        ),
      Boton(
        'Crear una similar',
        etiqueta: 'Crear una similar a ${p.producto.nombre}',
        icono: Lucide.refreshCw,
        variante: verDetalle ? Variante.claro : Variante.principal,
        alPulsar: () => context.go(rutaSimilar(p.publicacionId)),
      ),
      if (p.conteo.disponible > 0)
        Boton(
          'Despublicar',
          etiqueta: 'Despublicar ${p.producto.nombre}',
          icono: Lucide.eyeOff,
          variante: Variante.claro,
          alPulsar: despublicar,
        ),
    ],
  );
}
