import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/rutas.dart';
import '../../app/tema.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'ilustracion_bolsa.dart';

const _pasos = [
  (
    'Elige una bolsa',
    'Mira las bolsas disponibles en comercios de tu comuna.',
    Lucide.shoppingBag,
  ),
  (
    'Resérvala y paga',
    'Tienes hasta 10 minutos para pagar. Luego recibes un QR y un código de 6 dígitos.',
    Lucide.qrCode,
  ),
  (
    'Retírala en el local',
    'Ve en el horario indicado y muestra tu código.',
    Lucide.mapPin,
  ),
];

// Reglas del contrato que el vecino debe conocer antes de comprar.
const _reglas = [
  (
    'El contenido es sorpresa',
    'Antes de pagar verás el valor mínimo garantizado y los alérgenos.',
  ),
  ('La compra no se cancela', 'Una vez pagada, no se puede anular.'),
  ('Si no alcanzas a retirar', 'Se te devuelve el 30 % de lo que pagaste.'),
];

/// Portada pública.
class Inicio extends StatelessWidget {
  const Inicio({super.key});
  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final columnas = ancho > 800;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Contenedor(
          child: Padding(
            padding: const EdgeInsets.only(top: 56, bottom: 64),
            child: _Columnas(
              activas: columnas,
              espacio: 48,
              izquierda: 11,
              derecha: 10,
              centrar: true,
              children: [
                _presentacion(context, ancho),
                const IlustracionBolsa(),
              ],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: arena,
            border: Border.symmetric(horizontal: BorderSide(color: borde)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: Contenedor(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Titulo('Así funciona', tamano: 32, nivel: 2),
                const SizedBox(height: 32),
                _Columnas(
                  activas: columnas,
                  espacio: 40,
                  children: [
                    for (final (i, (titulo, detalle, icono)) in _pasos.indexed)
                      _Paso(
                        numero: i + 1,
                        titulo: titulo,
                        detalle: detalle,
                        icono: icono,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Contenedor(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 64),
            child: _Columnas(
              activas: columnas,
              espacio: columnas ? 48 : 24,
              izquierda: 1,
              derecha: 2,
              children: [
                const Titulo('Antes de comprar', tamano: 32, nivel: 2),
                Column(
                  children: [
                    for (final (i, (titulo, detalle)) in _reglas.indexed)
                      _Regla(
                        titulo: titulo,
                        detalle: detalle,
                        primera: i == 0,
                        columnas: columnas,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Contenedor(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 64),
            child: _Comercios(columnas: columnas),
          ),
        ),
      ],
    );
  }

  Widget _presentacion(BuildContext context, double ancho) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Lucide.mapPin, size: 18, color: cafe),
          const SizedBox(width: 8),
          Text(
            'Temuco y Padre Las Casas',
            style: letra(color: cafe, peso: 600),
          ),
        ],
      ),
      const SizedBox(height: 24),
      // Ancho limitado para cortar en tres líneas parejas, como la web anterior.
      ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (ancho * .05).clamp(40.0, 64.0) * 7.4,
        ),
        child: Titulo(
          'Comida buena, a mitad de precio o menos.',
          tamano: (ancho * .05).clamp(40.0, 64.0),
          alto: 1.08,
        ),
      ),
      const SizedBox(height: 24),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 544),
        child: Text(
          'Los comercios de tu barrio arman bolsas sorpresa con lo que no '
          'alcanzaron a vender. Tú pagas menos y esa comida no se pierde.',
          style: letra(tamano: 19, color: textoSuave, alto: 1.6),
        ),
      ),
      const SizedBox(height: 24),
      Boton(
        'Descubrir bolsas',
        iconoFinal: Lucide.arrowRight,
        alPulsar: () => context.go(descubrir),
      ),
    ],
  );
}

/// Dos o tres columnas en pantallas anchas; una sola en las angostas.
class _Columnas extends StatelessWidget {
  const _Columnas({
    required this.activas,
    required this.espacio,
    required this.children,
    this.izquierda = 1,
    this.derecha = 1,
    this.centrar = false,
  });
  final bool activas, centrar;
  final double espacio;
  final int izquierda, derecha;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    if (!activas) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, hijo) in children.indexed) ...[
            if (i > 0) SizedBox(height: espacio),
            hijo,
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: centrar
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        for (final (i, hijo) in children.indexed) ...[
          if (i > 0) SizedBox(width: espacio),
          Expanded(
            flex: children.length == 2 ? (i == 0 ? izquierda : derecha) : 1,
            child: hijo,
          ),
        ],
      ],
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.numero,
    required this.titulo,
    required this.detalle,
    required this.icono,
  });
  final int numero;
  final String titulo, detalle;
  final IconData icono;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: verde,
          borderRadius: BorderRadius.circular(radio),
        ),
        child: Icon(icono, size: 26, color: naranja),
      ),
      const SizedBox(height: 16),
      Titulo('$numero. $titulo', tamano: 22, nivel: 3),
      const SizedBox(height: 8),
      Text(detalle, style: letra(color: textoSuave, alto: 1.6)),
    ],
  );
}

class _Regla extends StatelessWidget {
  const _Regla({
    required this.titulo,
    required this.detalle,
    required this.primera,
    required this.columnas,
  });
  final String titulo, detalle;
  final bool primera, columnas;
  @override
  Widget build(BuildContext context) {
    final nombre = Text(titulo, style: letra(peso: 650, alto: 1.6));
    final texto = Text(detalle, style: letra(color: textoSuave, alto: 1.6));
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: primera ? 0 : 18, bottom: 18),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: borde)),
      ),
      child: columnas
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 10, child: nombre),
                const SizedBox(width: 24),
                Expanded(flex: 14, child: texto),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [nombre, const SizedBox(height: 4), texto],
            ),
    );
  }
}

class _Comercios extends StatelessWidget {
  const _Comercios({required this.columnas});
  final bool columnas;
  @override
  Widget build(BuildContext context) {
    final partes = [
      const Icon(Lucide.store, size: 40, color: naranja),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Titulo(
            '¿Tienes un comercio?',
            tamano: 26,
            nivel: 2,
            color: Colors.white,
          ),
          const SizedBox(height: 4),
          Text(
            'Vende lo que te quedó del día, sin pagar comisión.',
            style: letra(color: verdeSuave, alto: 1.6),
          ),
        ],
      ),
      Boton(
        'Ver portal del comercio',
        variante: Variante.claro,
        alPulsar: () => context.go(resumen),
      ),
    ];
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: columnas ? 40 : 24,
        vertical: columnas ? 36 : 28,
      ),
      decoration: BoxDecoration(
        color: verdeOscuro,
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: columnas
          ? Row(
              children: [
                partes[0],
                const SizedBox(width: 24),
                Expanded(child: partes[1]),
                const SizedBox(width: 24),
                partes[2],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                partes[0],
                const SizedBox(height: 24),
                partes[1],
                const SizedBox(height: 24),
                partes[2],
              ],
            ),
    );
  }
}
