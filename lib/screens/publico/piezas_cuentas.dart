import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../services/plataforma.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'terminos.dart';
import 'validacion_cuentas.dart';

/// Columna angosta con el título de la página, como Entrar.
class PaginaCuenta extends StatelessWidget {
  const PaginaCuenta({
    super.key,
    required this.titulo,
    required this.bajada,
    required this.children,
    this.ancho = 480,
  });
  final String titulo, bajada;
  final List<Widget> children;
  final double ancho;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ancho),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Titulo(titulo, tamano: tamanoTitulo(context)),
          Bajada(bajada),
          ...children,
        ],
      ),
    ),
  );
}

/// Subtítulo de una parte del formulario ("Datos del local").
class Seccion extends StatelessWidget {
  const Seccion(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Titulo(texto, tamano: 22, nivel: 2),
  );
}

/// Enlace de texto subrayado que lleva a otra página.
class Enlace extends StatelessWidget {
  const Enlace(this.texto, this.destino, {super.key});
  final String texto, destino;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      style: estiloBoton(
        alto: 44,
        peso: 400,
        relleno: const EdgeInsets.symmetric(horizontal: 4),
        radioBorde: 4,
        decoracion: TextDecoration.underline,
      ),
      onPressed: () => context.go(destino),
      child: Text(texto),
    ),
  );
}

/// Contraseña con el botón para mostrarla u ocultarla.
class CampoClave extends StatefulWidget {
  const CampoClave({
    super.key,
    required this.nombre,
    required this.controlador,
    required this.foco,
    this.error,
    this.nueva = true,
    this.alEnviar,
  });
  final String nombre;
  final TextEditingController controlador;
  final FocusNode foco;
  final String? error;

  /// Contraseña nueva: muestra la regla y lo indica al autocompletado.
  final bool nueva;
  final VoidCallback? alEnviar;
  @override
  State<CampoClave> createState() => _CampoClaveState();
}

class _CampoClaveState extends State<CampoClave> {
  bool mostrar = false;

  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_cambio);
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_cambio);
    super.dispose();
  }

  void _cambio() {
    if (widget.nueva) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final clave = widget.controlador.text;
    final escrita = clave.isNotEmpty;
    final campo = CampoTexto(
      controlador: widget.controlador,
      foco: widget.foco,
      invalido: widget.error != null,
      oculto: !mostrar,
      autocompletar: [
        widget.nueva ? AutofillHints.newPassword : AutofillHints.password,
      ],
      alEnviar: widget.alEnviar,
      sufijo: IconButton(
        tooltip: mostrar ? 'Ocultar contraseña' : 'Mostrar contraseña',
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Icon(
          mostrar ? Lucide.eyeOff : Lucide.eye,
          size: 20,
          color: textoSuave,
        ),
        onPressed: () => setState(() => mostrar = !mostrar),
      ),
    );
    return Campo(
      nombre: widget.nombre,
      error: widget.error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          campo,
          if (widget.nueva) ...[
            const SizedBox(height: 8),
            // RF-01: de 8 a 72 caracteres, con letras y números.
            for (final (texto, cumple) in reglasPassword(clave)) ...[
              Regla(texto: texto, cumple: cumple, marcar: escrita),
              const SizedBox(height: 2),
            ],
          ],
        ],
      ),
    );
  }
}

/// Casilla obligatoria de términos de uso y política de privacidad (RF-01,
/// RNF-39). Los dos nombres son enlaces a [rutaTerminos] que no dejan la
/// página, para no perder el formulario a medio llenar.
class CasillaTerminos extends StatefulWidget {
  const CasillaTerminos({
    super.key,
    required this.marcada,
    required this.foco,
    required this.alPulsar,
    this.error,
  });
  final bool marcada;
  final FocusNode foco;
  final VoidCallback alPulsar;
  final String? error;
  @override
  State<CasillaTerminos> createState() => _CasillaTerminosState();
}

class _CasillaTerminosState extends State<CasillaTerminos> {
  late final terminos = TapGestureRecognizer()..onTap = _abrir;
  late final privacidad = TapGestureRecognizer()..onTap = _abrir;

  void _abrir() => abrirTerminos(context);

  @override
  void dispose() {
    terminos.dispose();
    privacidad.dispose();
    super.dispose();
  }

  TextSpan _enlace(String texto, TapGestureRecognizer al) => TextSpan(
    text: texto,
    recognizer: al,
    style: letra(peso: 600, color: verde, decoracion: TextDecoration.underline),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Opcion(
        texto: 'Acepto los términos de uso y la política de privacidad.',
        rico: TextSpan(
          children: [
            const TextSpan(text: 'Acepto los '),
            _enlace('términos de uso', terminos),
            const TextSpan(text: ' y la '),
            _enlace('política de privacidad', privacidad),
            const TextSpan(text: '.'),
          ],
        ),
        marcada: widget.marcada,
        foco: widget.foco,
        invalido: widget.error != null,
        simple: true,
        alPulsar: widget.alPulsar,
      ),
      if (widget.error != null) MensajeError(widget.error!),
    ],
  );
}

/// Resultado de un envío: el mensaje y lo que se puede hacer después.
class Listo extends StatelessWidget {
  const Listo({
    super.key,
    required this.titulo,
    required this.detalle,
    this.icono = Lucide.check,
    this.children = const [],
  });
  final String titulo, detalle;
  final IconData icono;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: MensajePagina(
      titulo: titulo,
      detalle: detalle,
      icono: icono,
      children: children,
    ),
  );
}

/// Pantalla común para el responsable del comercio y el vecino.
class RevisarCorreo extends StatelessWidget {
  const RevisarCorreo(this.correo, {super.key});
  final String correo;

  @override
  Widget build(BuildContext context) => Listo(
    titulo: 'Revisa tu correo',
    detalle: Plataforma.movil
        ? 'Te enviamos un enlace a $correo. Cópialo desde tu correo '
              'y pégalo aquí para activar tu cuenta.'
        : 'Te enviamos un enlace a $correo. Ábrelo para activar tu '
              'cuenta y después entra con tu correo y contraseña.',
    children: [
      Boton(
        'Ir a Entrar',
        icono: Lucide.logIn,
        alPulsar: () => context.go('/entrar'),
      ),
      Boton(
        Plataforma.movil
            ? 'Pegar enlace de confirmación'
            : '¿No te llegó? Pide otro enlace',
        variante: Variante.claro,
        alPulsar: () => context.go(
          Uri(
            path: '/verificar-correo',
            queryParameters: {'correo': correo},
          ).toString(),
        ),
      ),
    ],
  );
}
