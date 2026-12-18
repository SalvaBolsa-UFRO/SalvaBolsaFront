import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';

/// Tarjeta blanca con un título de sección (h2) y su contenido.
class TarjetaSeccion extends StatelessWidget {
  const TarjetaSeccion({
    super.key,
    required this.titulo,
    required this.children,
  });
  final String titulo;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(maxWidth: 780),
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width <= 600 ? 20 : 28),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(bottom: 16),
          margin: const EdgeInsets.only(bottom: 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: borde)),
          ),
          child: Titulo(titulo, tamano: 22, nivel: 2),
        ),
        ...children,
      ],
    ),
  );
}

/// Nombre gris y valor debajo; el lector de pantalla los lee juntos.
class Dato extends StatelessWidget {
  const Dato(this.nombre, this.valores, {super.key});
  final String nombre;
  final List<String> valores;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nombre, style: letra(tamano: 15, color: textoSuave)),
          for (final v in valores)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(v, style: letra(alto: 1.6)),
            ),
        ],
      ),
    ),
  );
}

/// Insignia de estado (fondos o retiro).
class Insignia extends StatelessWidget {
  const Insignia(this.texto, {super.key, this.alerta = false});
  final String texto;
  final bool alerta;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: alerta ? const Color(0xfffbe9e7) : verdeSuave,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      texto,
      style: letra(tamano: 14, peso: 600, color: alerta ? rojo : verdeOscuro),
    ),
  );
}

/// Cifra grande con su nombre y una ayuda; la oscura es la principal.
class Cifra extends StatelessWidget {
  const Cifra(
    this.nombre,
    this.valor,
    this.ayuda, {
    super.key,
    this.oscura = false,
  });
  final String nombre, valor, ayuda;
  final bool oscura;
  @override
  Widget build(BuildContext context) {
    final color = oscura ? Colors.white : verdeOscuro;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: oscura ? verde : Colors.white,
          border: Border.all(color: oscura ? verde : borde),
          borderRadius: BorderRadius.circular(radioGrande),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nombre, style: letra(color: color, peso: 600, alto: 1.6)),
            const SizedBox(height: 8),
            Text(
              valor,
              style: letra(
                titulo: true,
                tamano: 32,
                peso: 650,
                alto: 1.2,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              ayuda,
              style: letra(
                tamano: 15,
                color: oscura ? Colors.white : textoSuave,
                alto: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cifras en columnas: una en teléfonos, dos en tabletas y todas en una fila
/// en pantallas anchas.
class CuadriculaCifras extends StatelessWidget {
  const CuadriculaCifras(this.cifras, {super.key});
  final List<Widget> cifras;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, medidas) {
      final columnas = medidas.maxWidth < 560
          ? 1
          : medidas.maxWidth < 900
          ? 2
          : cifras.length;
      final ancho = (medidas.maxWidth - 20 * (columnas - 1)) / columnas;
      return Wrap(
        spacing: 20,
        runSpacing: 20,
        children: [for (final c in cifras) SizedBox(width: ancho, child: c)],
      );
    },
  );
}
