import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/plantillas.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'piezas_producto.dart';

/// Un producto guardado (#15), con Editar y Archivar (#17).
class DetalleProducto extends StatefulWidget {
  const DetalleProducto({
    super.key,
    required this.cliente,
    required this.avisos,
    required this.id,
  });
  final Cliente cliente;
  final Avisos avisos;
  final String id;
  @override
  State<DetalleProducto> createState() => _DetalleProductoState();
}

class _DetalleProductoState extends State<DetalleProducto> {
  Plantilla? producto;
  ErrorApi? error;
  bool cargando = true;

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
      final datos = await widget.cliente.obtenerPlantilla(widget.id);
      if (mounted) setState(() => producto = datos);
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  Future<void> preguntarArchivar() async {
    final archivado = await showDialog<bool>(
      context: context,
      barrierColor: verdeOscuro.withValues(alpha: .6),
      builder: (_) => _VentanaArchivar(cliente: widget.cliente, id: widget.id),
    );
    if (archivado == true && mounted) {
      context.go(productos);
      widget.avisos.mostrar(productos, 'Producto archivado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && esNoDisponible(error!.estado)) {
      return const ProductoNoDisponible();
    }
    final p = producto;
    return EstadoCarga(
      cargando: cargando,
      error: error,
      reintentar: cargar,
      child: p == null ? const SizedBox.shrink() : _contenido(p),
    );
  }

  Widget _contenido(Plantilla p) {
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    // En pantallas angostas los botones van bajo el título.
    final acciones = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        Boton(
          'Usar en una bolsa',
          icono: Lucide.shoppingBag,
          alPulsar: () => context.go(
            Uri(
              path: '/comercio/bolsas/nueva',
              queryParameters: {'producto': p.plantillaId},
            ).toString(),
          ),
        ),
        Boton(
          'Editar',
          variante: Variante.claro,
          icono: Lucide.pencil,
          alPulsar: () => context.go('${rutaProducto(p.plantillaId)}/editar'),
        ),
        Boton(
          'Archivar',
          icono: Lucide.archive,
          variante: Variante.claro,
          alPulsar: preguntarArchivar,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Volver('Productos guardados', productos),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconoCategoria(p.categoria),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Titulo(p.nombre, tamano: tamanoTitulo(context)),
                  Text(
                    categorias[p.categoria] ?? p.categoria,
                    style: letra(color: textoSuave, alto: 1.6),
                  ),
                ],
              ),
            ),
            if (!p.archivada && !angosto) ...[
              const SizedBox(width: 16),
              acciones,
            ],
          ],
        ),
        if (!p.archivada && angosto) ...[const SizedBox(height: 16), acciones],
        if (p.archivada)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 24),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: arena,
              borderRadius: BorderRadius.circular(radio),
            ),
            child: Text(
              'Está archivado: no se puede editar ni usar en bolsas nuevas.',
              style: letra(alto: 1.6),
            ),
          ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 32),
          padding: EdgeInsets.symmetric(horizontal: angosto ? 20 : 28),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: borde),
            borderRadius: BorderRadius.circular(radioGrande),
          ),
          child: Column(
            children: [
              for (final (i, (nombre, valor)) in [
                (
                  'Contenido posible',
                  Text(p.descripcionContenido, style: letra(alto: 1.6)),
                ),
                ('Alérgenos', ListaAlergenos(p.alergenos)),
                (
                  'Valor de referencia',
                  Text(pesos(p.valorReferencia), style: letra(alto: 1.6)),
                ),
                (
                  'Creado',
                  Text(fechaHora(p.creadaEn), style: letra(alto: 1.6)),
                ),
                (
                  'Último cambio',
                  Text(fechaHora(p.actualizadaEn), style: letra(alto: 1.6)),
                ),
              ].indexed)
                _Dato(nombre, valor, primero: i == 0, angosto: angosto),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fila de la lista de datos: nombre a la izquierda y valor a la derecha.
class _Dato extends StatelessWidget {
  const _Dato(
    this.nombre,
    this.valor, {
    required this.primero,
    required this.angosto,
  });
  final String nombre;
  final Widget valor;
  final bool primero, angosto;
  @override
  Widget build(BuildContext context) {
    final etiqueta = Text(nombre, style: letra(color: textoSuave, alto: 1.6));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        border: primero ? null : const Border(top: BorderSide(color: borde)),
      ),
      child: MergeSemantics(
        child: angosto
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [etiqueta, const SizedBox(height: 4), valor],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 200, child: etiqueta),
                  const SizedBox(width: 24),
                  Expanded(child: valor),
                ],
              ),
      ),
    );
  }
}

class _VentanaArchivar extends StatefulWidget {
  const _VentanaArchivar({required this.cliente, required this.id});
  final Cliente cliente;
  final String id;
  @override
  State<_VentanaArchivar> createState() => _VentanaArchivarState();
}

class _VentanaArchivarState extends State<_VentanaArchivar> {
  bool archivando = false;
  String? error;

  Future<void> archivar() async {
    setState(() {
      archivando = true;
      error = null;
    });
    try {
      await widget.cliente.archivarPlantilla(widget.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (fallo) {
      if (mounted) {
        setState(() {
          error = comoErrorApi(fallo).mensaje;
          archivando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(24),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Titulo('¿Archivar este producto?', tamano: 24, nivel: 2),
            const SizedBox(height: 12),
            Text(
              'Dejará de aparecer al publicar bolsas. Lo que ya publicaste no '
              'cambia. No podrás volver a activarlo.',
              style: letra(alto: 1.6),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              MensajeError(error),
            ],
            const SizedBox(height: 20),
            Acciones(
              derecha: true,
              children: [
                Boton(
                  'Cancelar',
                  variante: Variante.claro,
                  alPulsar: archivando
                      ? null
                      : () => Navigator.of(context).pop(false),
                ),
                Boton(
                  archivando ? 'Archivando…' : 'Sí, archivar',
                  alPulsar: archivando ? null : archivar,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
