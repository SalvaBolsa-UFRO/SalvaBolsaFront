import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/perfil_vecino.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/piezas.dart';
import 'perfil.dart';
import 'validacion_perfil.dart';

/// Marco de los formularios del perfil: volver, título, error y botones.
class _PaginaEdicion extends StatelessWidget {
  const _PaginaEdicion({
    required this.titulo,
    required this.detalle,
    required this.guardando,
    required this.error,
    required this.guardar,
    required this.children,
  });
  final String titulo, detalle;
  final bool guardando;
  final String? error;
  final VoidCallback guardar;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Volver('Perfil', rutaPerfil),
      Titulo(titulo, tamano: tamanoTitulo(context)),
      Bajada(detalle),
      Formulario(
        children: [
          ...children,
          if (error != null) MensajeError(error),
          Acciones(
            children: [
              Boton(
                guardando ? 'Guardando…' : 'Guardar cambios',
                alPulsar: guardando ? null : guardar,
              ),
              Boton(
                'Cancelar',
                variante: Variante.claro,
                alPulsar: () => context.go(rutaPerfil),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Guarda los cambios y vuelve al perfil. Sin cambios, vuelve sin llamar
/// al backend.
mixin _Guardar<T extends StatefulWidget> on State<T> {
  PerfilVecino get perfilVecino;
  Avisos get avisos;
  bool guardando = false;
  ErrorApi? errorGuardar;

  Future<void> enviar(Map<String, Object?> cambios) async {
    if (guardando) return;
    setState(() {
      guardando = true;
      errorGuardar = null;
    });
    try {
      if (cambios.isNotEmpty) await perfilVecino.guardar(cambios);
      if (!mounted) return;
      context.go(rutaPerfil);
      avisos.mostrar(
        rutaPerfil,
        cambios.isEmpty
            ? 'No había cambios por guardar.'
            : 'Cambios guardados.',
      );
    } catch (fallo) {
      if (mounted) {
        setState(() {
          errorGuardar = comoErrorApi(fallo);
          guardando = false;
        });
      }
    }
  }
}

/// "Editar datos personales" (#28).
class EditarDatos extends StatelessWidget {
  const EditarDatos({super.key, required this.perfil, required this.avisos});
  final PerfilVecino perfil;
  final Avisos avisos;
  @override
  Widget build(BuildContext context) => CargaPerfil(
    perfil: perfil,
    pagina: (p) => _FormularioDatos(
      key: ValueKey(p.usuarioId),
      perfil: p,
      perfilVecino: perfil,
      avisos: avisos,
    ),
  );
}

class _FormularioDatos extends StatefulWidget {
  const _FormularioDatos({
    super.key,
    required this.perfil,
    required this.perfilVecino,
    required this.avisos,
  });
  final Perfil perfil;
  final PerfilVecino perfilVecino;
  final Avisos avisos;
  @override
  State<_FormularioDatos> createState() => _FormularioDatosState();
}

class _FormularioDatosState extends State<_FormularioDatos>
    with _Guardar<_FormularioDatos> {
  @override
  PerfilVecino get perfilVecino => widget.perfilVecino;
  @override
  Avisos get avisos => widget.avisos;

  late final nombre = TextEditingController(text: widget.perfil.nombre);
  // El campo muestra "+56" fijo: se guardan solo los 9 dígitos.
  late final celular = TextEditingController(
    text: widget.perfil.telefono.replaceFirst('+56', ''),
  );
  late final barrio = TextEditingController(text: widget.perfil.barrio ?? '');
  late final correo = TextEditingController(text: widget.perfil.email);
  late String comuna = widget.perfil.comuna;
  final focos = {
    for (final c in ['nombre', 'telefono', 'barrio']) c: FocusNode(),
  };
  bool intento = false;

  @override
  void initState() {
    super.initState();
    for (final c in [nombre, celular, barrio]) {
      c.addListener(() => setState(() {}));
    }
  }

  Resultado get validacion => validarDatos(
    nombre: nombre.text,
    telefono: celular.text,
    comuna: comuna,
    barrio: barrio.text,
    perfil: widget.perfil,
  );

  void guardar() {
    setState(() => intento = true);
    final r = validacion;
    if (r.cambios == null) {
      enfocarError(focos[focos.keys.firstWhere(r.errores.containsKey)]!);
      return;
    }
    enviar(r.cambios!);
  }

  @override
  void dispose() {
    for (final c in [nombre, celular, barrio, correo]) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final errores = intento ? validacion.errores : const <String, String>{};
    return _PaginaEdicion(
      titulo: 'Editar datos personales',
      detalle: 'El barrio es opcional. SalvaBolsa no pide tus datos bancarios.',
      guardando: guardando,
      error: errorGuardar?.mensaje,
      guardar: guardar,
      children: [
        Campo(
          nombre: 'Nombre',
          ayuda: '${largo(nombre.text)} de $maxNombre caracteres',
          error: errores['nombre'],
          child: CampoTexto(
            controlador: nombre,
            foco: focos['nombre'],
            invalido: errores.containsKey('nombre'),
            autocompletar: const [AutofillHints.name],
            alEnviar: guardar,
          ),
        ),
        CampoCelular(
          nombre: 'Celular',
          controlador: celular,
          foco: focos['telefono'],
          error: errores['telefono'],
          alEnviar: guardar,
        ),
        Campo(
          nombre: 'Correo',
          ayuda: 'Todavía no se puede cambiar desde la web.',
          child: CampoTexto(controlador: correo, soloLectura: true),
        ),
        Campo(
          nombre: 'Comuna',
          ayuda: 'Se usa para buscar bolsas si no compartes tu ubicación.',
          child: CampoLista<String>(
            valor: comuna,
            opciones: comunas,
            alCambiar: (v) => setState(() => comuna = v),
          ),
        ),
        Campo(
          nombre: 'Barrio (opcional)',
          ayuda: '${largo(barrio.text)} de $maxBarrio caracteres',
          error: errores['barrio'],
          child: CampoTexto(
            controlador: barrio,
            foco: focos['barrio'],
            invalido: errores.containsKey('barrio'),
            alEnviar: guardar,
          ),
        ),
      ],
    );
  }
}

/// "Editar preferencias" (#28): minutos del recordatorio y canales.
class EditarPreferencias extends StatelessWidget {
  const EditarPreferencias({
    super.key,
    required this.perfil,
    required this.avisos,
  });
  final PerfilVecino perfil;
  final Avisos avisos;
  @override
  Widget build(BuildContext context) => CargaPerfil(
    perfil: perfil,
    pagina: (p) => _FormularioPreferencias(
      key: ValueKey(p.usuarioId),
      perfil: p,
      perfilVecino: perfil,
      avisos: avisos,
    ),
  );
}

class _FormularioPreferencias extends StatefulWidget {
  const _FormularioPreferencias({
    super.key,
    required this.perfil,
    required this.perfilVecino,
    required this.avisos,
  });
  final Perfil perfil;
  final PerfilVecino perfilVecino;
  final Avisos avisos;
  @override
  State<_FormularioPreferencias> createState() => _PreferenciasState();
}

class _PreferenciasState extends State<_FormularioPreferencias>
    with _Guardar<_FormularioPreferencias> {
  @override
  PerfilVecino get perfilVecino => widget.perfilVecino;
  @override
  Avisos get avisos => widget.avisos;

  late int minutos = widget.perfil.preferencias.anticipacionRecordatorioMin;
  late List<String> elegidos = [...widget.perfil.preferencias.canales];
  final focoCanales = FocusNode(), focoMinutos = FocusNode();
  bool intento = false;

  void guardar() {
    setState(() => intento = true);
    final r = validarPreferencias(
      minutos: minutos,
      elegidos: elegidos,
      perfil: widget.perfil,
    );
    if (r.cambios == null) {
      enfocarError(focoCanales);
      return;
    }
    enviar(r.cambios!);
  }

  @override
  void dispose() {
    focoCanales.dispose();
    focoMinutos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final errorCanales = intento && elegidos.isEmpty
        ? 'Elige al menos una forma de avisarte.'
        : null;
    // El backend responde 422 cuando esos minutos no están habilitados.
    final errorMinutos = errorGuardar?.estado == 422
        ? errorGuardar!.mensaje
        : null;
    return _PaginaEdicion(
      titulo: 'Editar preferencias',
      detalle: 'Elige cuándo y cómo avisarte de tus retiros.',
      guardando: guardando,
      error: errorMinutos == null ? errorGuardar?.mensaje : null,
      guardar: guardar,
      children: [
        Campo(
          nombre: 'Recordatorio de retiro',
          ayuda: 'Antes de que empiece el horario de retiro.',
          error: errorMinutos,
          child: CampoLista<int>(
            valor: minutos,
            foco: focoMinutos,
            invalido: errorMinutos != null,
            opciones: {
              for (final m in opcionesRecordatorio(
                widget.perfil.preferencias.anticipacionRecordatorioMin,
              ))
                m: '$m minutos antes',
            },
            alCambiar: (v) => setState(() {
              minutos = v;
              errorGuardar = null;
            }),
          ),
        ),
        Grupo(
          titulo: 'Cómo te avisamos',
          error: errorCanales,
          children: [
            for (final (i, MapEntry(:key, :value)) in canales.entries.indexed)
              Opcion(
                texto: value,
                marcada: elegidos.contains(key),
                foco: i == 0 ? focoCanales : null,
                invalido: errorCanales != null,
                alPulsar: () => setState(
                  () => elegidos = elegidos.contains(key)
                      ? [...elegidos.where((c) => c != key)]
                      : [...elegidos, key],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
