import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';

/// Recorrido de la ayuda (RF-32).
enum Recorrido {
  vecino('Soy vecino · Buscar una bolsa', Lucide.search),
  comercio('Soy comercio · Gestionar bolsas', Lucide.store);

  const Recorrido(this.titulo, this.icono);
  final String titulo;
  final IconData icono;

  /// El de la dirección (?recorrido=comercio) o, si no viene, el del rol
  /// de la sesión (RF-32 A1). Sin sesión, el del vecino.
  static Recorrido elegir(String? pedido, String? rol) =>
      values.where((r) => r.name == pedido).firstOrNull ??
      (rol == 'COMERCIANTE' ? comercio : vecino);
}

typedef Pregunta = (String, String);

/// Contenido mínimo de RF-32: retención y máximo de bolsas, límite de retiro
/// y corte de cierre, liquidación 70/30, sin cancelación después del pago,
/// credencial sin conexión y código de respaldo, y umbral de retiro de
/// fondos.
const pasos = {
  Recorrido.vecino: [
    'En Descubrir, busca bolsas cerca de tu ubicación o de tu comuna.',
    'Agrega hasta 3 bolsas al carrito. Quedan reservadas para ti por 10 '
        'minutos, o hasta el límite de retiro si llega antes.',
    'Paga. La compra queda confirmada y no se puede cancelar.',
    'Ve al local dentro de la ventana de retiro y muestra tu credencial QR. '
        'El comercio la escanea o escribe tu código de respaldo.',
  ],
  Recorrido.comercio: [
    'En Productos, guarda los productos que sueles poner en tus bolsas.',
    'En Bolsas, publica bolsas para hoy con su precio, cantidad y ventana '
        'de retiro.',
    'Cuando llegue el vecino, abre Validar QR y escanea su credencial o '
        'escribe su código de respaldo. El 100 % del pago pasa a tu saldo.',
    'En Saldo, transfiere tu saldo disponible a tu cuenta desde \$5.000.',
  ],
};

const preguntas = {
  Recorrido.vecino: <Pregunta>[
    (
      '¿Cuánto tiempo se guarda una bolsa en el carrito?',
      'Hasta 10 minutos, o hasta el límite de retiro si llega antes. Puedes '
          'tener como máximo 3 bolsas reservadas a la vez. Si no pagas a '
          'tiempo, la bolsa vuelve a estar disponible para otros vecinos.',
    ),
    (
      '¿Hasta qué hora puedo retirar?',
      'Hasta el límite de retiro: 15 minutos después del fin de la ventana, '
          'pero nunca después de la hora de cierre del local. Por ejemplo, '
          'con la ventana 19:00–20:15 y cierre a las 21:00, el retiro es '
          'hasta las 20:30.',
    ),
    (
      '¿Qué pasa si no retiro mi bolsa?',
      'Al cierre del local se reparte lo que pagaste: el 70 % queda para el '
          'comercio, por el producto que se pierde, y te devolvemos el 30 %.',
    ),
    (
      '¿Puedo cancelar una compra?',
      'No. Después del pago la compra no se puede cancelar, ni por ti ni '
          'por el comercio.',
    ),
    (
      '¿Y si en el local no tengo internet?',
      'En la aplicación móvil tu credencial QR se ve sin conexión si la '
          'abriste con conexión al menos una vez antes de ir. La credencial '
          'dura 3 horas. Si el comercio no puede leer el QR, dile tu código '
          'de respaldo de 6 dígitos.',
    ),
  ],
  Recorrido.comercio: <Pregunta>[
    (
      '¿Cuándo se acepta un retiro?',
      'Desde el inicio de la ventana hasta el límite de retiro: 15 minutos '
          'después del fin de la ventana, sin pasar tu hora de cierre. '
          'Después del límite ya no se aceptan validaciones.',
    ),
    (
      '¿Qué pasa si el vecino no retira?',
      'A tu hora de cierre (el corte de cierre) se reparte el pago: el 70 % '
          'pasa a tu saldo por la merma y el 30 % se devuelve al vecino. El '
          'producto se descarta.',
    ),
    (
      '¿Puedo cancelar una bolsa vendida?',
      'No. Una compra pagada no se puede cancelar, ni por el vecino ni por '
          'el comercio.',
    ),
    (
      '¿Qué hago si no puedo leer el QR?',
      'Escribe el código de respaldo de 6 dígitos que te dice el vecino. El '
          'vecino puede mostrar su credencial sin conexión, pero para validar '
          'el retiro tu equipo necesita conexión.',
    ),
    (
      '¿Cuánto tiempo queda reservada una bolsa en el carrito de un vecino?',
      'Hasta 10 minutos, o hasta el límite de retiro si llega antes. Cada '
          'vecino puede reservar como máximo 3 bolsas a la vez.',
    ),
    (
      '¿Cuándo puedo retirar mis fondos?',
      'Cuando tu saldo disponible llega a \$5.000. Se transfiere todo el '
          'saldo disponible a tu cuenta.',
    ),
  ],
};

/// Ayuda por rol (P-10, RF-32). Es pública; en el portal del comercio
/// muestra solo su recorrido.
class PaginaAyuda extends StatelessWidget {
  const PaginaAyuda({super.key, required this.recorrido, this.elegir = true});
  final Recorrido recorrido;

  /// Muestra los botones para cambiar de recorrido.
  final bool elegir;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Titulo('Ayuda', tamano: tamanoTitulo(context)),
          const Bajada('Cómo funciona SalvaBolsa y sus reglas principales.'),
          if (elegir) ...[
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final r in Recorrido.values)
                  Semantics(
                    selected: r == recorrido,
                    child: Boton(
                      r.titulo,
                      icono: r.icono,
                      variante: r == recorrido
                          ? Variante.principal
                          : Variante.claro,
                      alPulsar: () => context.go('/ayuda?recorrido=${r.name}'),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 32),
          Titulo(recorrido.titulo, tamano: 26, nivel: 2),
          const SizedBox(height: 16),
          for (final (i, paso) in pasos[recorrido]!.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: verdeSuave,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        semanticsLabel: 'Paso ${i + 1}:',
                        style: letra(peso: 700, color: verde),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(paso, style: letra(alto: 1.6)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          const Titulo('Preguntas frecuentes', tamano: 22, nivel: 2),
          for (final (pregunta, respuesta) in preguntas[recorrido]!) ...[
            const SizedBox(height: 20),
            Titulo(pregunta, tamano: 18, nivel: 3),
            const SizedBox(height: 6),
            Text(respuesta, style: letra(color: textoSuave, alto: 1.6)),
          ],
        ],
      ),
    ),
  );
}
