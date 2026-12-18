import 'package:material_ui/material_ui.dart';

import '../app/tema.dart';
import '../models/plantilla.dart';

/// Etiquetas con los alérgenos.
class ListaAlergenos extends StatelessWidget {
  const ListaAlergenos(this.lista, {super.key});
  final List<String> lista;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Alérgenos',
    container: true,
    explicitChildNodes: true,
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final a in lista)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: arena,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(alergenos[a] ?? a, style: letra(tamano: 14)),
          ),
      ],
    ),
  );
}
