import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/cliente.dart';
import '../../../services/compra.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'reglas_compra.dart';

/// "Agregar al carrito" (RF-20). Un visitante primero entra y vuelve a la
/// misma búsqueda (RF-03 A3). Un doble clic no retiene dos bolsas: el
/// botón se desactiva y la clave se reutiliza si la red falla.
class BotonAgregar extends StatefulWidget {
  const BotonAgregar({
    super.key,
    required this.cliente,
    required this.rol,
    required this.publicacionId,
    required this.etiqueta,
    this.alAgotarse,
  });
  final Cliente cliente;
  final String? rol;
  final String publicacionId, etiqueta;

  /// Se avisa si el backend responde que ya no quedan bolsas (RF-19 A1).
  final VoidCallback? alAgotarse;
  @override
  State<BotonAgregar> createState() => _BotonAgregarState();
}

class _BotonAgregarState extends State<BotonAgregar> {
  bool agregando = false;
  bool limite = false;
  String? error, clave;

  Future<void> agregar() async {
    if (agregando) return;
    if (widget.rol == null) {
      context.go(
        Uri(
          path: '/entrar',
          queryParameters: {'volver': GoRouterState.of(context).uri.toString()},
        ).toString(),
      );
      return;
    }
    setState(() {
      agregando = true;
      error = null;
      limite = false;
    });
    final miClave = clave ??= nuevaClave();
    try {
      await widget.cliente.agregarAlCarrito(widget.publicacionId, miClave);
      clave = null;
      if (mounted) context.go(rutaCarrito);
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mismaClave(e)) clave = null;
      if (e.codigo == 'STOCK_AGOTADO') widget.alAgotarse?.call();
      if (mounted) {
        setState(() {
          agregando = false;
          error = mensajeCompra(e);
          limite = e.codigo == 'LIMITE_RETENCIONES_ALCANZADO';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Boton(
        agregando ? 'Agregando…' : 'Agregar al carrito',
        etiqueta: agregando ? null : 'Agregar al carrito: ${widget.etiqueta}',
        icono: Lucide.shoppingBag,
        ancho: true,
        alPulsar: agregando ? null : agregar,
      ),
      if (error != null) ...[const SizedBox(height: 8), MensajeError(error)],
      if (limite) ...[
        const SizedBox(height: 8),
        Boton(
          'Ir al carrito',
          variante: Variante.claro,
          icono: Lucide.shoppingCart,
          ancho: true,
          alPulsar: () => context.go(rutaCarrito),
        ),
      ],
    ],
  );
}
