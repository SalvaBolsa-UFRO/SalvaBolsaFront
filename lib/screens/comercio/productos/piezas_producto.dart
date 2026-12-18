import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';

export '../../../widgets/icono_categoria.dart';
export '../../../widgets/lista_alergenos.dart';

const productos = '/comercio/productos';
String rutaProducto(String id) => '$productos/${Uri.encodeComponent(id)}';

/// El mismo mensaje sirve si el producto no existe o es de otro comercio.
class ProductoNoDisponible extends StatelessWidget {
  const ProductoNoDisponible({super.key});
  @override
  Widget build(BuildContext context) => MensajePagina(
    titulo: 'No encontramos este producto',
    detalle: 'Puede que la dirección esté mal.',
    icono: Lucide.searchX,
    children: [
      Boton('Ver mis productos', alPulsar: () => context.go(productos)),
    ],
  );
}

/// Respuestas que significan "no existe o no es tuyo".
bool esNoDisponible(int estado) => const [400, 403, 404].contains(estado);
