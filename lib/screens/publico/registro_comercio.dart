import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vecino.dart';
import '../../services/cliente.dart';
import '../../services/cuentas.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';
import '../../widgets/piezas.dart';
import 'piezas_cuentas.dart';
import 'validacion_cuentas.dart';

/// El responsable confirma su correo antes de iniciar sesión.
class RegistroComercio extends StatefulWidget {
  const RegistroComercio({super.key, required this.cliente});
  final Cliente cliente;
  @override
  State<RegistroComercio> createState() => _RegistroComercioState();
}

/// Campos en el orden de la página; las claves son las rutas del contrato.
const _campos = [
  'responsable.nombre',
  'responsable.email',
  'responsable.telefono',
  'responsable.password',
  'rutComercial',
  'credencialHabilitante.numero',
  'local.nombreComercial',
  'local.direccion',
  'local.comuna',
  'local.telefonoContacto',
  'local.horaCierre',
  'local.horarioHabitualRetiro.inicio',
  'local.horarioHabitualRetiro.fin',
  'aceptaTerminos',
];

class _RegistroComercioState extends State<RegistroComercio> {
  final textos = {
    for (final c in _campos)
      if (c != 'local.comuna' && c != 'aceptaTerminos')
        c: TextEditingController(),
  };
  final focos = {for (final c in _campos) c: FocusNode()};
  String? comuna, error, nombreLocal, correoPendiente;
  bool acepta = false, enviando = false;
  Map<String, String> errores = {};

  void mostrarErrores(Map<String, String> nuevos) {
    setState(() => errores = nuevos);
    enfocarError(focos[_campos.firstWhere(nuevos.containsKey)]!);
  }

  Future<void> enviar() async {
    if (enviando) return;
    String t(String c) => textos[c]!.text;
    final r = validarComercio(
      nombre: t('responsable.nombre'),
      email: t('responsable.email'),
      telefono: t('responsable.telefono'),
      password: t('responsable.password'),
      rut: t('rutComercial'),
      patente: t('credencialHabilitante.numero'),
      nombreComercial: t('local.nombreComercial'),
      direccion: t('local.direccion'),
      comuna: comuna,
      telefonoLocal: t('local.telefonoContacto'),
      cierre: t('local.horaCierre'),
      inicio: t('local.horarioHabitualRetiro.inicio'),
      fin: t('local.horarioHabitualRetiro.fin'),
      acepta: acepta,
    );
    setState(() => error = null);
    if (r.cuerpo == null) return mostrarErrores(r.errores);
    setState(() {
      errores = {};
      enviando = true;
    });
    try {
      final pendiente = await widget.cliente.registrarComercio(r.cuerpo!);
      if (!mounted) return;
      setState(() {
        if (pendiente) {
          final responsable = r.cuerpo!['responsable'] as Map;
          correoPendiente = responsable['email'] as String;
        } else {
          nombreLocal = t('local.nombreComercial').trim();
        }
      });
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      final campo = campoDelServidor(
        e,
        _campos,
        textos400: {
          'responsable.email':
              'Escribe un correo válido, por ejemplo nombre@correo.cl.',
          'responsable.telefono': errorTelefono,
          'local.telefonoContacto': errorTelefono,
          'rutComercial': 'Escribe el RUT con guion. Ejemplo: 76543210-3.',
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
    for (final c in textos.values) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  Widget texto(
    String clave,
    String nombre, {
    String? ayuda,
    bool corto = false,
    TextInputType? teclado,
    Iterable<String>? autocompletar,
  }) => Campo(
    nombre: nombre,
    ayuda: ayuda,
    error: errores[clave],
    child: CampoTexto(
      controlador: textos[clave]!,
      foco: focos[clave],
      corto: corto,
      invalido: errores.containsKey(clave),
      teclado: teclado,
      autocompletar: autocompletar,
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (correoPendiente != null) return RevisarCorreo(correoPendiente!);
    if (nombreLocal != null) {
      return Listo(
        titulo: 'Tu comercio quedó activo',
        detalle:
            '$nombreLocal ya tiene su cuenta. Te enviamos un correo de '
            'bienvenida. Entra para guardar tus productos y publicar bolsas.',
        children: [
          Boton(
            'Ir a Entrar',
            icono: Lucide.logIn,
            alPulsar: () => context.go('/entrar'),
          ),
        ],
      );
    }
    const hora = 'Formato de 24 horas. Ejemplo: 20:30.';
    return PaginaCuenta(
      titulo: 'Registrar mi comercio',
      bajada:
          'Para comercios de Temuco y Padre Las Casas. Te enviaremos un '
          'enlace al correo del responsable para activar la cuenta.',
      children: [
        AutofillGroup(
          child: Formulario(
            children: [
              const Seccion('Responsable'),
              texto(
                'responsable.nombre',
                'Nombre',
                autocompletar: const [AutofillHints.name],
              ),
              texto(
                'responsable.email',
                'Correo',
                teclado: TextInputType.emailAddress,
                autocompletar: const [AutofillHints.email],
              ),
              CampoCelular(
                nombre: 'Celular',
                controlador: textos['responsable.telefono']!,
                foco: focos['responsable.telefono'],
                error: errores['responsable.telefono'],
              ),
              CampoClave(
                nombre: 'Contraseña',
                controlador: textos['responsable.password']!,
                foco: focos['responsable.password']!,
                error: errores['responsable.password'],
              ),
              const Seccion('Comercio'),
              texto(
                'rutComercial',
                'RUT del comercio',
                ayuda: 'Con guion y dígito verificador. Ejemplo: 76543210-3.',
                corto: true,
              ),
              texto(
                'credencialHabilitante.numero',
                'Número de patente comercial',
                corto: true,
              ),
              const Seccion('Local'),
              texto(
                'local.nombreComercial',
                'Nombre del local',
                autocompletar: const [AutofillHints.organizationName],
              ),
              texto(
                'local.direccion',
                'Dirección de retiro',
                ayuda: 'Calle y número, donde los vecinos retiran las bolsas.',
                autocompletar: const [AutofillHints.streetAddressLine1],
              ),
              Campo(
                nombre: 'Comuna',
                error: errores['local.comuna'],
                child: CampoLista<String>(
                  valor: comuna,
                  opciones: comunas,
                  foco: focos['local.comuna'],
                  invalido: errores.containsKey('local.comuna'),
                  pista: 'Elige la comuna',
                  alCambiar: (v) => setState(() => comuna = v),
                ),
              ),
              CampoCelular(
                nombre: 'Teléfono de contacto del local',
                controlador: textos['local.telefonoContacto']!,
                foco: focos['local.telefonoContacto'],
                error: errores['local.telefonoContacto'],
              ),
              texto(
                'local.horaCierre',
                'Hora de cierre',
                ayuda: hora,
                corto: true,
                teclado: TextInputType.datetime,
              ),
              texto(
                'local.horarioHabitualRetiro.inicio',
                'Horario habitual de retiro: desde',
                ayuda: hora,
                corto: true,
                teclado: TextInputType.datetime,
              ),
              texto(
                'local.horarioHabitualRetiro.fin',
                'Horario habitual de retiro: hasta',
                ayuda: 'Debe terminar a más tardar a la hora de cierre.',
                corto: true,
                teclado: TextInputType.datetime,
              ),
              CasillaTerminos(
                marcada: acepta,
                foco: focos['aceptaTerminos']!,
                error: errores['aceptaTerminos'],
                alPulsar: () => setState(() => acepta = !acepta),
              ),
              if (error != null) MensajeError(error),
              Boton(
                enviando ? 'Registrando…' : 'Registrar mi comercio',
                icono: Lucide.store,
                ancho: true,
                alPulsar: enviando ? null : enviar,
              ),
              const Enlace('¿Ya tienes cuenta? Entrar', '/entrar'),
            ],
          ),
        ),
      ],
    );
  }
}
