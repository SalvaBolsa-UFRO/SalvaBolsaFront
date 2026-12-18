import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/plataforma.dart';
import '../../../services/publicaciones.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/piezas.dart';
import 'piezas_bolsa.dart';

/// Paso 2 de 2: resumen, declaración sanitaria y publicar (RF-09, RNF-41).
class PasoRevisar extends StatefulWidget {
  const PasoRevisar({
    super.key,
    required this.cliente,
    required this.previa,
    required this.cuerpo,
    required this.editar,
    required this.publicada,
    required this.rechazada,
  });
  final Cliente cliente;
  final Previsualizacion previa;
  final Map<String, dynamic> cuerpo;

  /// Vuelve al paso 1 con los mismos datos (RF-09 A1).
  final VoidCallback editar;
  final ValueChanged<PublicacionComercio> publicada;

  /// El servidor rechazó los datos: se corrigen en el paso 1.
  final ValueChanged<ErrorApi> rechazada;
  @override
  State<PasoRevisar> createState() => _PasoRevisarState();
}

class _PasoRevisarState extends State<PasoRevisar> {
  /// Una clave por resumen: si se reintenta tras un corte, el servidor no
  /// publica dos veces.
  final clave = claveNueva();
  bool declarada = false, publicando = false;
  String? error;

  Future<void> publicar() async {
    if (publicando || !declarada) return;
    setState(() {
      publicando = true;
      error = null;
    });
    try {
      final p = await widget.cliente.publicarBolsas(
        widget.cuerpo,
        clave: clave,
      );
      if (mounted) widget.publicada(p);
    } catch (fallo) {
      if (!mounted) return;
      final e = comoErrorApi(fallo);
      // Sin conexión o falla del servidor: se puede reintentar aquí.
      if (e.estado == 0 || e.estado >= 500) {
        setState(() {
          error = e.mensaje;
          publicando = false;
        });
      } else {
        widget.rechazada(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.previa;
    final v = p.ventana;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Plataforma.movil ? 'Paso 2 de 2' : '2 DE 2',
          style: letra(color: cafe, peso: 650, alto: 1.6),
        ),
        Titulo('Revisar publicación', tamano: tamanoTitulo(context)),
        const Bajada('Revisa los datos antes de publicar.'),
        const SizedBox(height: 32),
        Datos([
          ('Producto', p.producto.nombre),
          (
            'Categoría',
            categorias[p.producto.categoria] ?? p.producto.categoria,
          ),
          ('Cantidad', nBolsas(p.cantidad)),
          ('Precio por bolsa', pesos(p.precio)),
          ('Valor mínimo por bolsa', pesos(p.valorMinimo)),
          ('Descuento', '${p.descuento} %'),
          ('Ahorro mínimo por bolsa', pesos(p.ahorroMinimo)),
          ('Ventana de retiro, hoy', ventanaHoraria(v.inicio, v.fin)),
          ('Límite de retiro', hora(v.limiteRetiro)),
          ('Cierre del local', hora(v.corteCierre)),
          ('Comisión', '${p.comision} %'),
        ]),
        const SizedBox(height: 24),
        Cifras(children: [Cifra('Total si se retiran todas', pesos(p.total))]),
        const SizedBox(height: 24),
        Opcion(
          texto:
              'Declaro que los productos estarán dentro de su fecha de '
              'vencimiento y aptos para el consumo al momento del retiro.',
          marcada: declarada,
          alPulsar: publicando
              ? () {}
              : () => setState(() => declarada = !declarada),
        ),
        const SizedBox(height: 16),
        MensajeError(error),
        const SizedBox(height: 8),
        Acciones(
          children: [
            Boton(
              publicando
                  ? 'Publicando…'
                  : p.cantidad == 1
                  ? 'Publicar 1 bolsa'
                  : 'Publicar ${p.cantidad} bolsas',
              alPulsar: declarada && !publicando ? publicar : null,
            ),
            Boton(
              'Editar datos',
              variante: Variante.claro,
              alPulsar: publicando ? null : widget.editar,
            ),
          ],
        ),
      ],
    );
  }
}
