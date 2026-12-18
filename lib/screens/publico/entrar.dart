import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';
import '../../services/autenticacion.dart';
import '../../services/cliente.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'piezas_cuentas.dart';
import 'validacion_cuentas.dart';

final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Revisa el formulario antes de enviarlo. Devuelve los errores por campo.
Map<String, String> revisarEntrada(String email, String password) => {
  if (email.trim().isEmpty)
    'email': 'Escribe tu correo.'
  else if (!_correo.hasMatch(email.trim()))
    'email': 'Escribe un correo válido, por ejemplo nombre@correo.cl.',
  if (password.isEmpty) 'password': 'Escribe tu contraseña.',
};

/// Inicio de sesión (P-21, RF-03). Al entrar, el router lleva a cada rol a su
/// página de inicio o a la página que pidió.
class PaginaEntrar extends StatefulWidget {
  const PaginaEntrar({
    super.key,
    required this.cliente,
    this.pedida = false,
    this.vencida = false,
  });
  final Cliente cliente;

  /// Llegó desde una página que necesita sesión.
  final bool pedida;

  /// La sesión anterior terminó por inactividad o fue rechazada.
  final bool vencida;
  @override
  State<PaginaEntrar> createState() => _PaginaEntrarState();
}

class _PaginaEntrarState extends State<PaginaEntrar> {
  final email = TextEditingController(), password = TextEditingController();
  final focoEmail = FocusNode(), focoPassword = FocusNode();
  Map<String, String> errores = {};
  String? error;
  bool enviando = false, mostrar = false;
  bool sugerirConfirmar = false;

  Future<void> enviar() async {
    if (enviando) return;
    final revision = revisarEntrada(email.text, password.text);
    setState(() {
      errores = revision;
      error = null;
      sugerirConfirmar = false;
    });
    if (revision.isNotEmpty) {
      (revision.containsKey('email') ? focoEmail : focoPassword).requestFocus();
      return;
    }
    setState(() => enviando = true);
    try {
      await widget.cliente.iniciarSesion(email.text.trim(), password.text);
      TextInput.finishAutofillContext();
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      setState(() {
        // 401: mensaje genérico, sin decir qué dato falló (RF-03 A1).
        error = switch (e.estado) {
          400 || 401 || 422 => 'Correo o contraseña incorrectos.',
          423 => mensajeCuentaBloqueada(e),
          _ => e.mensaje,
        };
        password.clear();
        sugerirConfirmar = e.estado == 401;
      });
      focoPassword.requestFocus();
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    focoEmail.dispose();
    focoPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aviso = widget.vencida
        ? 'Tu sesión terminó. Entra de nuevo para continuar.'
        : widget.pedida
        ? 'Necesitas entrar con tu cuenta para ver esa página.'
        : null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Titulo('Entrar', tamano: tamanoTitulo(context)),
            const SizedBox(height: 8),
            const Bajada('Entra con el correo y la contraseña de tu cuenta.'),
            if (aviso != null) ...[
              const SizedBox(height: 20),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: arena,
                    borderRadius: BorderRadius.circular(radio),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Lucide.lock, size: 20, color: texto),
                      const SizedBox(width: 10),
                      Expanded(child: Text(aviso, style: letra(alto: 1.6))),
                    ],
                  ),
                ),
              ),
            ],
            AutofillGroup(
              child: Formulario(
                children: [
                  Campo(
                    nombre: 'Correo',
                    error: errores['email'],
                    child: CampoTexto(
                      controlador: email,
                      foco: focoEmail,
                      invalido: errores.containsKey('email'),
                      teclado: TextInputType.emailAddress,
                      autocompletar: const [
                        AutofillHints.email,
                        AutofillHints.username,
                      ],
                      alEnviar: () => focoPassword.requestFocus(),
                    ),
                  ),
                  Campo(
                    nombre: 'Contraseña',
                    error: errores['password'],
                    child: CampoTexto(
                      controlador: password,
                      foco: focoPassword,
                      invalido: errores.containsKey('password'),
                      oculto: !mostrar,
                      autocompletar: const [AutofillHints.password],
                      alEnviar: enviar,
                      sufijo: IconButton(
                        tooltip: mostrar
                            ? 'Ocultar contraseña'
                            : 'Mostrar contraseña',
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: Icon(
                          mostrar ? Lucide.eyeOff : Lucide.eye,
                          size: 20,
                          color: textoSuave,
                        ),
                        onPressed: () => setState(() => mostrar = !mostrar),
                      ),
                    ),
                  ),
                  if (error != null) MensajeError(error),
                  if (sugerirConfirmar)
                    const Enlace(
                      '¿Aún no confirmas tu correo? Reenvía la confirmación',
                      '/verificar-correo',
                    ),
                  Boton(
                    enviando ? 'Entrando…' : 'Entrar',
                    icono: Lucide.logIn,
                    ancho: true,
                    alPulsar: enviando ? null : enviar,
                  ),
                  const Enlace(
                    '¿Olvidaste tu contraseña?',
                    '/recuperar-password',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Titulo('¿No tienes cuenta?', tamano: 22, nivel: 2),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                Boton(
                  'Crear cuenta',
                  icono: Lucide.user,
                  variante: Variante.claro,
                  alPulsar: () => context.go('/registro/vecino'),
                ),
                Boton(
                  'Registrar mi comercio',
                  icono: Lucide.store,
                  variante: Variante.claro,
                  alPulsar: () => context.go('/registro/comercio'),
                ),
              ],
            ),
            const Enlace(
              '¿No te llegó el correo para confirmar tu cuenta?',
              '/verificar-correo',
            ),
          ],
        ),
      ),
    );
  }
}
