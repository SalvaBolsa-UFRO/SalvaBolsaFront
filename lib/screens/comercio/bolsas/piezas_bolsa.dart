import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/publicacion.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'validacion.dart';

/// El mismo mensaje sirve si la publicación no existe o es de otro comercio.
class PublicacionNoDisponible extends StatelessWidget {
  const PublicacionNoDisponible({super.key});
  @override
  Widget build(BuildContext context) => MensajePagina(
    titulo: 'No encontramos esta publicación',
    detalle: 'Puede que la dirección esté mal.',
    icono: Lucide.searchX,
    children: [Boton('Ver mis bolsas', alPulsar: () => context.go(bolsas))],
  );
}

/// Campos de dos en dos; en pantallas angostas, uno bajo otro.
class Pares extends StatelessWidget {
  const Pares({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, medidas) {
      const minimo = 240.0, espacio = 24.0;
      final columnas = ((medidas.maxWidth + espacio) / (minimo + espacio))
          .floor()
          .clamp(1, children.length);
      final ancho = (medidas.maxWidth - espacio * (columnas - 1)) / columnas;
      return Wrap(
        spacing: espacio,
        runSpacing: 28,
        children: [
          for (final hijo in children) SizedBox(width: ancho, child: hijo),
        ],
      );
    },
  );
}

/// Nombre y cifra destacada, leídos juntos.
class Cifra extends StatelessWidget {
  const Cifra(this.nombre, this.valor, {super.key});
  final String nombre, valor;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(nombre, style: letra(alto: 1.6)),
        Text(
          valor,
          style: letra(tamano: 22, peso: 650, color: verdeOscuro, alto: 1.6),
        ),
      ],
    ),
  );
}

/// Recuadro verde con cifras.
class Cifras extends StatelessWidget {
  const Cifras({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: verdeSuave,
      borderRadius: BorderRadius.circular(radio),
    ),
    child: Wrap(spacing: 48, runSpacing: 16, children: children),
  );
}

/// Lista de datos: nombre a la izquierda y valor a la derecha; en
/// pantallas angostas, uno bajo otro.
class Datos extends StatelessWidget {
  const Datos(this.filas, {super.key});
  final List<(String, String)> filas;
  @override
  Widget build(BuildContext context) {
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    Widget etiqueta(String t) =>
        Text(t, style: letra(color: textoSuave, alto: 1.6));
    Widget valorDe(String t) => Text(t, style: letra(peso: 550, alto: 1.6));
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: angosto ? 20 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        children: [
          for (final (i, (nombre, valor)) in filas.indexed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(top: BorderSide(color: borde)),
              ),
              child: MergeSemantics(
                child: angosto
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [etiqueta(nombre), valorDe(valor)],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 220, child: etiqueta(nombre)),
                          const SizedBox(width: 24),
                          Expanded(child: valorDe(valor)),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Cantidades por estado; solo las que no son cero, salvo Disponibles.
class Conteos extends StatelessWidget {
  const Conteos(this.c, {super.key});
  final ConteoBolsas c;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (nombre, n, fuerte) in [
        ('Disponibles', c.disponible, true),
        ('Reservadas', c.reservada, false),
        ('Retiradas', c.retirada, false),
        ('Expiradas', c.expirada, false),
        ('Despublicadas', c.despublicada, false),
      ])
        if (fuerte || n > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: fuerte && n > 0 ? verdeSuave : arena,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$nombre: $n',
              style: letra(
                tamano: 15,
                peso: fuerte ? 650 : 450,
                color: fuerte && n > 0 ? verdeOscuro : texto,
              ),
            ),
          ),
    ],
  );
}

/// "1 bolsa", "4 bolsas".
String nBolsas(int n) => n == 1 ? '1 bolsa' : '$n bolsas';
