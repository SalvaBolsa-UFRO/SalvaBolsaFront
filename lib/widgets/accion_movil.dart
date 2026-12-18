import 'package:material_ui/material_ui.dart';

/// Permite que una pantalla coloque su acción en el pie del marco móvil.
class AccionMovil extends InheritedWidget {
  const AccionMovil({super.key, required this.destino, required super.child});
  final ValueNotifier<Widget?> destino;

  static bool disponible(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccionMovil>() != null;

  static Widget fijar(
    BuildContext context, {
    required Widget? accion,
    required Widget child,
  }) {
    final pie = context.dependOnInheritedWidgetOfExactType<AccionMovil>();
    if (pie != null) {
      // El pie está fuera del contenido desplazable y se redibuja por separado.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) pie.destino.value = accion;
      });
    }
    return child;
  }

  @override
  bool updateShouldNotify(AccionMovil anterior) => anterior.destino != destino;
}
