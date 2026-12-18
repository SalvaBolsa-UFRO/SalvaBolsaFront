import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/cliente.dart';
import '../../services/cuentas.dart';
import '../../services/plataforma.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'pegar_enlace_correo.dart';
import 'piezas_cuentas.dart';
import 'validacion_cuentas.dart';
import 'verificar_correo.dart';

/// Pide el enlace para cambiar la contraseña (P-24, RF-04). El mensaje es el
/// mismo exista o no el correo.
class RecuperarPassword extends StatelessWidget {
  const RecuperarPassword({super.key, required this.cliente});
  final Cliente cliente;
  @override
  Widget build(BuildContext context) => PaginaCuenta(
    titulo: 'Recuperar contraseña',
    bajada:
        'Escribe el correo de tu cuenta. Te enviaremos un enlace para crear '
        'una contraseña nueva; sirve una sola vez y vence en 30 minutos.',
    children: [
      FormularioCorreo(
        boton: 'Enviar enlace',
        pedir: cliente.recuperarPassword,
      ),
      if (Plataforma.movil)
        const Enlace('Pegar enlace de recuperación', '/restablecer-password'),
      const Enlace('Volver a Entrar', '/entrar'),
    ],
  );
}

/// Crea la contraseña nueva con el enlace del correo (RF-04 pasos 4 y 5).
class RestablecerPassword extends StatefulWidget {
  const RestablecerPassword({super.key, required this.cliente, this.token});
  final Cliente cliente;
  final String? token;
  @override
  State<RestablecerPassword> createState() => _RestablecerPasswordState();
}

class _RestablecerPasswordState extends State<RestablecerPassword> {
  final password = TextEditingController();
  final foco = FocusNode();
  String? errorCampo, error;
  bool enviando = false, listo = false;

  /// El enlace ya no sirve: vencido, usado o desconocido (RF-04 A1).
  String? enlace;

  Future<void> enviar() async {
    if (enviando) return;
    final revision = revisarPassword(password.text);
    setState(() {
      errorCampo = revision;
      error = null;
    });
    if (revision != null) return enfocarError(foco);
    setState(() => enviando = true);
    try {
      await widget.cliente.restablecerPassword(widget.token!, password.text);
      if (mounted) setState(() => listo = true);
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      if (e.codigo == 'PASSWORD_NO_CUMPLE' ||
          (e.estado == 400 && e.campos.contains('nuevaPassword'))) {
        setState(() => errorCampo = textoError(e));
        enfocarError(foco);
      } else if (e.estado == 400 ||
          e.estado == 404 ||
          e.codigo == 'ENLACE_YA_USADO' ||
          e.codigo == 'ENLACE_EXPIRADO') {
        setState(
          () => enlace = e.estado == 400 || e.estado == 404
              ? 'Este enlace no es válido'
              : 'El enlace expiró',
        );
      } else {
        setState(() => error = textoError(e));
      }
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  void dispose() {
    password.dispose();
    foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (listo) {
      return Listo(
        titulo: 'Tu contraseña cambió',
        detalle:
            'Cerramos las sesiones abiertas de tu cuenta. Entra con tu '
            'contraseña nueva.',
        children: [
          Boton(
            'Entrar',
            icono: Lucide.logIn,
            alPulsar: () => context.go('/entrar'),
          ),
        ],
      );
    }
    final faltaToken = (widget.token ?? '').isEmpty;
    if (Plataforma.movil && faltaToken) {
      return const PaginaCuenta(
        titulo: 'Crear contraseña nueva',
        bajada:
            'Copia el enlace de recuperación desde tu correo y pégalo aquí.',
        children: [
          PegarEnlaceCorreo(ruta: '/restablecer-password'),
          Enlace('Pedir otro enlace', '/recuperar-password'),
        ],
      );
    }
    if (faltaToken || enlace != null) {
      return Listo(
        titulo: enlace ?? 'Este enlace no es válido',
        detalle:
            'Los enlaces sirven una sola vez y vencen a los 30 minutos. Pide '
            'otro para cambiar tu contraseña.',
        icono: Lucide.hourglass,
        children: [
          Boton(
            'Pedir otro enlace',
            alPulsar: () => context.go('/recuperar-password'),
          ),
          if (Plataforma.movil)
            const Enlace('Pegar otro enlace', '/restablecer-password'),
        ],
      );
    }
    return PaginaCuenta(
      titulo: 'Crea tu contraseña nueva',
      bajada: 'Al guardarla cerraremos las sesiones abiertas de tu cuenta.',
      children: [
        AutofillGroup(
          child: Formulario(
            children: [
              CampoClave(
                nombre: 'Contraseña nueva',
                controlador: password,
                foco: foco,
                error: errorCampo,
                alEnviar: enviar,
              ),
              if (error != null) MensajeError(error),
              Boton(
                enviando ? 'Guardando…' : 'Guardar contraseña',
                ancho: true,
                alPulsar: enviando ? null : enviar,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
