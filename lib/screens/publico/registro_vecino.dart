import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vecino.dart';
import '../../services/cliente.dart';
import '../../services/cuentas.dart';
import '../../services/plataforma.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'piezas_cuentas.dart';
import 'validacion_cuentas.dart';

/// Registro de vecino (P-22, RF-01). La cuenta queda pendiente hasta que el
/// vecino abre el enlace del correo.
class RegistroVecino extends StatefulWidget {
  const RegistroVecino({super.key, required this.cliente});
  final Cliente cliente;
  @override
  State<RegistroVecino> createState() => _RegistroVecinoState();
}

class _RegistroVecinoState extends State<RegistroVecino> {
  final nombre = TextEditingController(),
      email = TextEditingController(),
      celular = TextEditingController(),
      password = TextEditingController(),
      barrio = TextEditingController();
  final focos = {
    for (final c in [
      'nombre',
      'email',
      'telefono',
      'password',
      'comuna',
      'barrio',
      'aceptaTerminos',
    ])
      c: FocusNode(),
  };
  String? comuna, error, registrado;
  bool acepta = false, enviando = false;
  Map<String, String> errores = {};

  void mostrarErrores(Map<String, String> nuevos) {
    setState(() => errores = nuevos);
    enfocarError(focos[focos.keys.firstWhere(nuevos.containsKey)]!);
  }

  Future<void> enviar() async {
    if (enviando) return;
    final r = validarVecino(
      nombre: nombre.text,
      email: email.text,
      telefono: celular.text,
      password: password.text,
      comuna: comuna,
      barrio: barrio.text,
      acepta: acepta,
    );
    setState(() => error = null);
    if (r.cuerpo == null) return mostrarErrores(r.errores);
    setState(() {
      errores = {};
      enviando = true;
    });
    try {
      await widget.cliente.registrarVecino(r.cuerpo!);
      if (mounted) setState(() => registrado = r.cuerpo!['email'] as String);
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      final campo = campoDelServidor(
        e,
        focos.keys,
        textos400: {
          'email': 'Escribe un correo válido, por ejemplo nombre@correo.cl.',
          'telefono': errorTelefono,
        },
      );
      if (campo != null) return mostrarErrores({campo.$1: campo.$2});
      setState(() => error = textoError(e));
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  void dispose() {
    for (final c in [nombre, email, celular, password, barrio]) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (registrado != null) {
      return Listo(
        titulo: 'Revisa tu correo',
        detalle: Plataforma.movil
            ? 'Te enviamos un enlace a $registrado. Cópialo desde tu correo '
                  'y pégalo aquí para activar tu cuenta.'
            : 'Te enviamos un enlace a $registrado. Ábrelo para activar tu '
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
                queryParameters: {'correo': registrado},
              ).toString(),
            ),
          ),
        ],
      );
    }
    return PaginaCuenta(
      titulo: 'Crear cuenta de vecino',
      bajada:
          'Con tu cuenta puedes comprar bolsas y ver tus rescates. Te '
          'enviaremos un correo para confirmarla.',
      children: [
        AutofillGroup(
          child: Formulario(
            children: [
              Campo(
                nombre: 'Nombre',
                error: errores['nombre'],
                child: CampoTexto(
                  controlador: nombre,
                  foco: focos['nombre'],
                  invalido: errores.containsKey('nombre'),
                  autocompletar: const [AutofillHints.name],
                ),
              ),
              Campo(
                nombre: 'Correo',
                error: errores['email'],
                child: CampoTexto(
                  controlador: email,
                  foco: focos['email'],
                  invalido: errores.containsKey('email'),
                  teclado: TextInputType.emailAddress,
                  autocompletar: const [AutofillHints.email],
                ),
              ),
              CampoCelular(
                nombre: 'Celular',
                controlador: celular,
                foco: focos['telefono'],
                error: errores['telefono'],
              ),
              CampoClave(
                nombre: 'Contraseña',
                controlador: password,
                foco: focos['password']!,
                error: errores['password'],
              ),
              Campo(
                nombre: 'Comuna',
                ayuda: 'SalvaBolsa funciona en Temuco y Padre Las Casas.',
                error: errores['comuna'],
                child: CampoLista<String>(
                  valor: comuna,
                  opciones: comunas,
                  foco: focos['comuna'],
                  invalido: errores.containsKey('comuna'),
                  pista: 'Elige tu comuna',
                  alCambiar: (v) => setState(() => comuna = v),
                ),
              ),
              Campo(
                nombre: 'Barrio (opcional)',
                ayuda: 'Hasta $maxBarrio caracteres.',
                error: errores['barrio'],
                child: CampoTexto(
                  controlador: barrio,
                  foco: focos['barrio'],
                  invalido: errores.containsKey('barrio'),
                ),
              ),
              CasillaTerminos(
                marcada: acepta,
                foco: focos['aceptaTerminos']!,
                error: errores['aceptaTerminos'],
                alPulsar: () => setState(() => acepta = !acepta),
              ),
              if (error != null) MensajeError(error),
              Boton(
                enviando ? 'Creando cuenta…' : 'Crear cuenta',
                ancho: true,
                alPulsar: enviando ? null : enviar,
              ),
              const Enlace('¿Ya tienes cuenta? Entrar', '/entrar'),
              const Enlace(
                '¿Tienes un comercio? Regístralo aquí',
                '/registro/comercio',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
