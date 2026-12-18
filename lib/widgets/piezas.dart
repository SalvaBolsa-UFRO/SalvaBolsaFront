import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/tema.dart';

/// Logo que lleva al inicio.
class Logo extends StatelessWidget {
  const Logo({super.key});
  @override
  Widget build(BuildContext context) => TextButton(
    style: estiloBoton(alto: 44, relleno: EdgeInsets.zero, radioBorde: 4),
    onPressed: () => context.go('/'),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/imagenes/marca.png',
          width: 36,
          height: 36,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'SalvaBolsa',
            semanticsLabel: 'SalvaBolsa, ir al inicio',
            style: letra(
              titulo: true,
              tamano: 22,
              peso: 700,
              alto: 1,
              color: verdeOscuro,
            ),
          ),
        ),
      ],
    ),
  );
}

enum Variante { principal, claro }

/// Botón de la marca: naranja (principal) o blanco con borde (claro).
class Boton extends StatelessWidget {
  const Boton(
    this.texto, {
    super.key,
    required this.alPulsar,
    this.variante = Variante.principal,
    this.icono,
    this.iconoFinal,
    this.ancho = false,
    this.etiqueta,
  });
  final String texto;

  /// Lo que lee el lector de pantalla, si debe decir más que el texto.
  final String? etiqueta;
  final VoidCallback? alPulsar;
  final Variante variante;
  final IconData? icono, iconoFinal;
  final bool ancho;
  @override
  Widget build(BuildContext context) {
    final principal = variante == Variante.principal;
    final boton = TextButton(
      style: estiloBoton(
        fondo: principal ? naranja : Colors.white,
        fondoEncima: principal ? naranjaFuerte : arena,
        linea: principal ? null : borde,
      ),
      onPressed: alPulsar,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 20),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              texto,
              textAlign: TextAlign.center,
              semanticsLabel: etiqueta,
            ),
          ),
          if (iconoFinal != null) ...[
            const SizedBox(width: 10),
            Icon(iconoFinal, size: 20),
          ],
        ],
      ),
    );
    // Desactivado (por ejemplo, mientras guarda) se ve más claro.
    final visible = alPulsar == null
        ? Opacity(opacity: .6, child: boton)
        : boton;
    return ancho ? SizedBox(width: double.infinity, child: visible) : visible;
  }
}

/// Mensaje centrado para páginas sin contenido: en preparación, sin permiso
/// o no encontradas.
class MensajePagina extends StatelessWidget {
  const MensajePagina({
    super.key,
    required this.titulo,
    required this.detalle,
    required this.icono,
    this.children = const [],
  });
  final String titulo, detalle;
  final IconData icono;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 512),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 80),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: verdeSuave,
                  shape: BoxShape.circle,
                ),
                child: Icon(icono, size: 32, color: verde),
              ),
              const SizedBox(height: 16),
              Titulo(
                titulo,
                tamano: (ancho * .04).clamp(32.0, 40.0),
                alineacion: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                detalle,
                textAlign: TextAlign.center,
                style: letra(color: textoSuave, alto: 1.6),
              ),
              if (children.isNotEmpty) const SizedBox(height: 24),
              for (final (i, hijo) in children.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                hijo,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ancho máximo de página con márgenes laterales de 24 px.
class Contenedor extends StatelessWidget {
  const Contenedor({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: anchoPagina),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}
