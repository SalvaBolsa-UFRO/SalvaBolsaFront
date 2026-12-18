import 'package:material_ui/material_ui.dart';

import '../app/tema.dart';
import 'iconos.dart';

const _iconos = {
  'PANADERIA_PASTELERIA': Lucide.croissant,
  'FRUTAS_VERDURAS': Lucide.apple,
  'LACTEOS': Lucide.milk,
  'FIAMBRERIA': Lucide.ham,
  'ABARROTES': Lucide.shoppingBasket,
};

/// Cuadro verde con el icono de la categoría.
class IconoCategoria extends StatelessWidget {
  const IconoCategoria(this.categoria, {super.key, this.fondo = verdeSuave});
  final String categoria;
  final Color fondo;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Icon(_iconos[categoria] ?? Lucide.package, size: 24, color: verde),
    ),
  );
}
