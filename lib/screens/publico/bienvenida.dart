import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'ilustracion_bolsa.dart';

/// Primera pantalla de la app en el teléfono, sin sesión: reemplaza a la
/// portada de la web.
class Bienvenida extends StatelessWidget {
  const Bienvenida({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, medidas) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: medidas.maxHeight - 44),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(alignment: Alignment.centerLeft, child: Logo()),
            const SizedBox(height: 16),
            const SizedBox(height: 260, child: IlustracionBolsa()),
            const SizedBox(height: 24),
            Titulo(
              'Comida buena, a mitad de precio o menos.',
              tamano: 34,
              alto: 1.15,
            ),
            const SizedBox(height: 12),
            Text(
              'Bolsas sorpresa con lo que los locales de Temuco y '
              'Padre Las Casas no alcanzaron a vender.',
              style: letra(tamano: 17, color: textoSuave, alto: 1.55),
            ),
            const SizedBox(height: 32),
            Boton(
              'Entrar',
              icono: Lucide.logIn,
              ancho: true,
              alPulsar: () => context.go('/entrar'),
            ),
            const SizedBox(height: 12),
            Boton(
              'Crear cuenta',
              variante: Variante.claro,
              ancho: true,
              alPulsar: () => context.go('/registro/vecino'),
            ),
            const SizedBox(height: 12),
            TextButton(
              style: estiloBoton(
                color: verdeOscuro,
                alto: 48,
                peso: 550,
                decoracion: TextDecoration.underline,
              ),
              onPressed: () => context.go('/registro/comercio'),
              child: const Text('Tengo un comercio'),
            ),
          ],
        ),
      ),
    ),
  );
}
