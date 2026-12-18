import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/rutas.dart';
import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/bolsa_cercana.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../widgets/icono_categoria.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../compra/boton_agregar.dart';
import 'filtros.dart';

/// Detalle de una bolsa. Lleva los filtros de Descubrir para medir la
/// distancia desde la misma comuna y volver a la misma búsqueda.
String rutaBolsa(String id, [Map<String, Object> consulta = const {}]) => Uri(
  path: '$descubrir/${Uri.encodeComponent(id)}',
  queryParameters: consulta.isEmpty ? null : consulta,
).toString();

/// Tarjeta de una publicación cercana. Cada dato se lee de una vez.
class TarjetaBolsa extends StatelessWidget {
  const TarjetaBolsa(
    this.bolsa, {
    super.key,
    required this.cliente,
    required this.rol,
    this.consulta = const {},
  });
  final BolsaCercana bolsa;

  /// Filtros de Descubrir, en la dirección del detalle.
  final Map<String, Object> consulta;
  final Cliente cliente;

  /// Sin cuenta se ofrece agregar y se pide entrar; un comercio no compra.
  final String? rol;
  @override
  Widget build(BuildContext context) {
    final b = bolsa;
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.5);
    final fuerte = letra(tamano: 15, peso: 650, color: texto, alto: 1.5);
    final comuna = comunas[b.comuna] ?? b.comuna;
    // Contenedor propio: el lector recorre una tarjeta entera antes de
    // pasar a la siguiente, aunque estén lado a lado.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: borde),
          borderRadius: BorderRadius.circular(radioGrande),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Row(
                children: [
                  IconoCategoria(b.categoria),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      categorias[b.categoria] ?? b.categoria,
                      style: letra(tamano: 15, color: textoSuave),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: naranja,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '−${b.descuentoPorcentaje} %',
                      semanticsLabel: '${b.descuentoPorcentaje} % de descuento',
                      style: letra(peso: 650, color: texto),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Titulo(
              b.nombreComercial,
              tamano: 22,
              nivel: 2,
              color: verdeOscuro,
              alto: 1.3,
            ),
            Text(b.nombre, style: letra(alto: 1.6, color: texto)),
            const SizedBox(height: 20),
            _Dato(
              icono: Lucide.mapPin,
              texto: TextSpan(
                children: [
                  TextSpan(text: distancia(b.distanciaMetros), style: fuerte),
                  TextSpan(text: ' · ${b.direccion}, $comuna'),
                ],
              ),
              estilo: suave,
            ),
            const SizedBox(height: 10),
            _Dato(
              icono: Lucide.clock,
              texto: TextSpan(
                children: [
                  TextSpan(
                    text: ventanaHoraria(b.ventana.inicio, b.ventana.fin),
                    style: fuerte,
                  ),
                  TextSpan(
                    text: ' · Retiro hasta las ${hora(b.ventana.limiteRetiro)}',
                  ),
                ],
              ),
              estilo: suave,
            ),
            const SizedBox(height: 10),
            _Dato(
              icono: Lucide.shieldCheck,
              texto: TextSpan(
                text:
                    'Valor mínimo garantizado: '
                    '${pesos(b.valorMinimoGarantizado)}',
              ),
              estilo: suave,
            ),
            const SizedBox(height: 20),
            const Spacer(),
            const Divider(height: 1, thickness: 1, color: borde),
            const SizedBox(height: 16),
            MergeSemantics(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(
                    pesos(b.precioRemate),
                    semanticsLabel: 'Precio ${pesos(b.precioRemate)}',
                    style: letra(tamano: 26, peso: 700, color: cafe, alto: 1.3),
                  ),
                  Text(quedan(b.bolsasDisponibles), style: letra(alto: 1.6)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (rol != 'COMERCIANTE') ...[
              BotonAgregar(
                cliente: cliente,
                rol: rol,
                publicacionId: b.publicacionId,
                etiqueta: '${b.nombre}, ${b.nombreComercial}',
              ),
              const SizedBox(height: 10),
            ],
            Boton(
              'Ver bolsa',
              etiqueta: 'Ver bolsa: ${b.nombre}, ${b.nombreComercial}',
              variante: rol == 'COMERCIANTE'
                  ? Variante.principal
                  : Variante.claro,
              ancho: true,
              alPulsar: () => context.go(rutaBolsa(b.publicacionId, consulta)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto, required this.estilo});
  final IconData icono;
  final InlineSpan texto;
  final TextStyle estilo;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(icono, size: 18, color: textoSuave),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text.rich(texto, style: estilo)),
      ],
    ),
  );
}
