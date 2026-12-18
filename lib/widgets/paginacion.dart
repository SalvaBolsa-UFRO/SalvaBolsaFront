import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/tema.dart';
import 'piezas.dart';

/// Anterior, "Página 2 de 5" y Siguiente. No se muestra si hay una sola.
class Paginacion extends StatelessWidget {
  const Paginacion({
    super.key,
    required this.pagina,
    required this.total,
    required this.ir,
  });
  final int pagina, total;

  /// Dirección de cada página.
  final String Function(int pagina) ir;
  @override
  Widget build(BuildContext context) {
    if (total <= 1) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: 'Páginas',
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 32),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 24,
            runSpacing: 12,
            children: [
              if (pagina > 1)
                Boton(
                  'Anterior',
                  variante: Variante.claro,
                  alPulsar: () => context.go(ir(pagina - 1)),
                ),
              Text('Página $pagina de $total', style: letra(alto: 1.6)),
              if (pagina < total)
                Boton(
                  'Siguiente',
                  variante: Variante.claro,
                  alPulsar: () => context.go(ir(pagina + 1)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
