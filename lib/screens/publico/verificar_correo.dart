import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/rutas.dart';
import '../../app/tema.dart';
import '../../services/cliente.dart';
import '../../services/cuentas.dart';
import '../../services/plataforma.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'pegar_enlace_correo.dart';
import 'piezas_cuentas.dart';
import 'validacion_cuentas.dart';

/// Pide un enlace por correo con un mensaje genérico, exista o no la cuenta
/// (RF-01 A3 y RF-04).
class FormularioCorreo extends StatefulWidget {
  const FormularioCorreo({
    super.key,
    required this.boton,
    required this.pedir,
    this.inicial,
  });
  final String boton;
  final Future<String> Function(String email) pedir;
  final String? inicial;
  @override
  State<FormularioCorreo> createState() => _FormularioCorreoState();
}

class _FormularioCorreoState extends State<FormularioCorreo> {
  late final email = TextEditingController(text: widget.inicial);
  final foco = FocusNode();
  String? errorCampo, error, enviado;
  bool enviando = false;

  Future<void> enviar() async {
    if (enviando) return;
    final revision = revisarCorreo(email.text);
    setState(() {
      errorCampo = revision;
      error = enviado = null;
    });
    if (revision != null) return enfocarError(foco);
    setState(() => enviando = true);
    try {
      final mensaje = await widget.pedir(email.text.trim());
      if (mounted) setState(() => enviado = mensaje);
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      if (e.estado == 400) {
        setState(
          () => errorCampo =
              'Escribe un correo válido, por ejemplo nombre@correo.cl.',
        );
        enfocarError(foco);
      } else {
        setState(() => error = textoError(e));
      }
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Formulario(
    children: [
      Campo(
        nombre: 'Correo',
        error: errorCampo,
        child: CampoTexto(
          controlador: email,
          foco: foco,
          invalido: errorCampo != null,
          teclado: TextInputType.emailAddress,
          autocompletar: const [AutofillHints.email],
          alEnviar: enviar,
        ),
      ),
      if (error != null) MensajeError(error),
      Semantics(
        liveRegion: true,
        child: enviado == null
            ? const SizedBox(width: double.infinity)
            : Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: verdeSuave,
                  borderRadius: BorderRadius.circular(radio),
                ),
                child: Text(
                  enviado!.endsWith('.') ? enviado! : '${enviado!}.',
                  style: letra(alto: 1.6),
                ),
              ),
      ),
      Boton(
        enviando ? 'Enviando…' : widget.boton,
        ancho: true,
        alPulsar: enviando ? null : enviar,
      ),
    ],
  );
}

/// Abre el enlace del correo de confirmación (RF-01 paso 6) o pide otro
/// (RF-01 A3). La misma dirección confirma un cambio de correo (RF-05 A1).
class VerificarCorreo extends StatefulWidget {
  const VerificarCorreo({
    super.key,
    required this.cliente,
    this.token,
    this.correo,
    this.rol,
  });
  final Cliente cliente;
  final String? token, correo;

  /// Rol de la sesión abierta, si la hay.
  final String? rol;
  @override
  State<VerificarCorreo> createState() => _VerificarCorreoState();
}

class _VerificarCorreoState extends State<VerificarCorreo> {
  late bool confirmando = (widget.token ?? '').isNotEmpty;
  bool confirmado = false;
  ErrorApi? fallo;

  @override
  void initState() {
    super.initState();
    if (confirmando) confirmar();
  }

  Future<void> confirmar() async {
    if (fallo != null) {
      setState(() {
        confirmando = true;
        fallo = null;
      });
    }
    try {
      await widget.cliente.confirmarCorreo(widget.token!);
      if (mounted) setState(() => confirmado = true);
    } catch (e) {
      if (mounted) setState(() => fallo = comoErrorApi(e));
    } finally {
      if (mounted) setState(() => confirmando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (confirmando) {
      return Semantics(
        liveRegion: true,
        child: const PaginaCuenta(
          titulo: 'Confirmando tu correo…',
          bajada: 'Espera un momento.',
          children: [],
        ),
      );
    }
    if (confirmado) {
      final rol = widget.rol;
      return Listo(
        titulo: 'Tu correo quedó confirmado',
        detalle: rol == null
            ? 'Tu cuenta está activa. Ya puedes entrar con tu correo y '
                  'contraseña.'
            : 'Desde ahora usamos este correo para tu cuenta.',
        children: [
          rol == null
              ? Boton(
                  'Entrar',
                  icono: Lucide.logIn,
                  alPulsar: () => context.go('/entrar'),
                )
              : Boton(
                  'Ir a mi página',
                  alPulsar: () => context.go(inicioDe(rol)),
                ),
        ],
      );
    }
    final e = fallo;
    // Sin conexión o error del servidor: el enlace puede seguir sirviendo.
    if (e != null && (e.estado == 0 || e.estado >= 500)) {
      return Listo(
        titulo: 'No pudimos confirmar tu correo',
        detalle: textoError(e),
        icono: Lucide.refreshCw,
        children: [Boton('Reintentar', alPulsar: confirmar)],
      );
    }
    final (titulo, bajada) = switch (e?.codigo) {
      null when Plataforma.movil => (
        'Confirmar correo',
        'Copia el enlace de confirmación desde tu correo y pégalo aquí.',
      ),
      null when (widget.token ?? '').isEmpty => (
        'Pide otro enlace de confirmación',
        'Escribe el correo con que creaste tu cuenta y te enviaremos otro '
            'enlace para confirmarla.',
      ),
      'ENLACE_YA_USADO' => (
        'Este enlace ya fue usado',
        'Si ya confirmaste tu correo, entra con tu cuenta. Si no, pide otro '
            'enlace.',
      ),
      'ENLACE_EXPIRADO' => (
        'El enlace expiró',
        'Pide otro enlace para confirmar tu correo.',
      ),
      'EMAIL_YA_REGISTRADO' => (
        'No pudimos cambiar tu correo',
        'El correo ya está registrado en otra cuenta.',
      ),
      _ => (
        'Este enlace no es válido',
        'Revisa que lo hayas copiado completo o pide otro enlace.',
      ),
    };
    return PaginaCuenta(
      titulo: titulo,
      bajada: bajada,
      children: [
        if (Plataforma.movil && e?.codigo != 'EMAIL_YA_REGISTRADO')
          const PegarEnlaceCorreo(ruta: '/verificar-correo'),
        if (e?.codigo != 'EMAIL_YA_REGISTRADO')
          FormularioCorreo(
            boton: 'Enviar otro enlace',
            inicial: widget.correo,
            pedir: widget.cliente.reenviarConfirmacion,
          ),
        if (widget.rol == null) const Enlace('Ir a Entrar', '/entrar'),
      ],
    );
  }
}
