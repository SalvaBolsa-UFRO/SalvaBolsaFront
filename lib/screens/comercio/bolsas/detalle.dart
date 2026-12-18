import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/publicaciones.dart';
import '../../../widgets/formulario.dart';
import '../productos/piezas_producto.dart' show IconoCategoria, esNoDisponible;
import 'despublicar.dart';
import 'lista.dart';
import 'piezas_bolsa.dart';
import 'validacion.dart';

/// Una publicación propia con sus cantidades y pedidos (#21, RF-11).
class DetallePublicacion extends StatefulWidget {
  const DetallePublicacion({
    super.key,
    required this.cliente,
    required this.avisos,
    required this.id,
  });
  final Cliente cliente;
  final Avisos avisos;
  final String id;
  @override
  State<DetallePublicacion> createState() => _DetallePublicacionState();
}

class _DetallePublicacionState extends State<DetallePublicacion> {
  PublicacionComercio? p;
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
      final datos = await widget.cliente.obtenerPublicacion(widget.id);
      if (mounted) setState(() => p = datos);
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  Future<void> despublicar() async {
    final d = await preguntarDespublicar(context, widget.cliente, p!);
    if (d == null || !mounted) return;
    widget.avisos.mostrar(rutaBolsa(widget.id), avisoDespublicadas(d));
    cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && esNoDisponible(error!.estado)) {
      return const PublicacionNoDisponible();
    }
    final datos = p;
    return EstadoCarga(
      cargando: cargando && datos == null,
      error: error,
      reintentar: cargar,
      child: datos == null ? const SizedBox.shrink() : _contenido(datos),
    );
  }

  Widget _contenido(PublicacionComercio p) {
    final v = p.ventana;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Volver('Bolsas', bolsas),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconoCategoria(p.producto.categoria),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Titulo(p.producto.nombre, tamano: tamanoTitulo(context)),
                  Text(
                    categorias[p.producto.categoria] ?? p.producto.categoria,
                    style: letra(color: textoSuave, alto: 1.6),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        EstadoVenta(p.ventaAbierta),
        const SizedBox(height: 24),
        Conteos(p.conteo),
        const SizedBox(height: 24),
        AccionesPublicacion(p, despublicar: despublicar),
        const SizedBox(height: 32),
        Datos([
          ('Ventana de retiro', ventanaRetiro(v.inicio, v.fin)),
          ('Límite de retiro', hora(v.limiteRetiro)),
          ('Cierre del local', hora(v.corteCierre)),
          ('Precio por bolsa', pesos(p.precio)),
          ('Valor mínimo por bolsa', pesos(p.valorMinimo)),
          ('Descuento', '${p.descuento} %'),
          ('Bolsas publicadas', nBolsas(p.conteo.total)),
          ('Total si se retiran todas', pesos(p.total)),
          ('Publicada', fechaHora(p.creadaEn)),
        ]),
        const SizedBox(height: 32),
        const Titulo('Pedidos por retirar', tamano: 24, nivel: 2),
        const SizedBox(height: 12),
        if (p.pedidos.isEmpty)
          Text(
            'Todavía no hay pedidos pagados de esta publicación.',
            style: letra(color: textoSuave, alto: 1.6),
          )
        else
          PedidosPorRetirar(p.pedidos),
      ],
    );
  }
}
