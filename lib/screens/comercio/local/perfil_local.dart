import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/comercio.dart';
import '../../../models/finanzas.dart';
import '../../../models/vecino.dart' show comunas;
import '../../../services/cliente.dart';
import '../../../services/finanzas.dart';
import '../../../services/formato.dart';
import '../../../services/perfil_local.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../../publico/validacion_cuentas.dart' show textoError;
import '../piezas_dinero.dart';
import 'cuenta_abono.dart';
import 'reglas_local.dart';

/// Perfil del local (RF-06, P-20): datos del local, horario y cuenta de
/// abono.
class PaginaLocal extends StatefulWidget {
  const PaginaLocal({super.key, required this.cliente, required this.avisos});
  final Cliente cliente;
  final Avisos avisos;
  @override
  State<PaginaLocal> createState() => _PaginaLocalState();
}

class _PaginaLocalState extends State<PaginaLocal> {
  PerfilLocal? perfil;
  CuentaAbono? cuenta;
  ErrorApi? error;
  bool cargando = true;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  /// La cuenta llega enmascarada en el perfil. Si el perfil no se puede
  /// leer, se busca en el saldo para no impedir registrarla.
  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final datos = await widget.cliente.obtenerPerfilLocal();
      if (mounted) {
        setState(() {
          perfil = datos;
          cuenta = datos.cuentaAbono;
        });
      }
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
      try {
        final s = await widget.cliente.obtenerSaldo();
        if (mounted) setState(() => cuenta = s.cuentaAbono);
      } catch (_) {
        // Sin saldo no se sabe si hay cuenta: se muestra el formulario.
      }
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Titulo('Perfil del local', tamano: tamanoTitulo(context)),
      const Bajada(
        'Los datos que ven los vecinos, tu horario y la cuenta donde recibes '
        'tus retiros de fondos.',
      ),
      const SizedBox(height: 32),
      if (cargando)
        EstadoCarga(
          cargando: true,
          error: null,
          reintentar: cargar,
          child: const SizedBox.shrink(),
        )
      else ...[
        EstadoCarga(
          cargando: false,
          error: error,
          reintentar: cargar,
          child: perfil == null
              ? const SizedBox.shrink()
              : _SeccionDatos(
                  cliente: widget.cliente,
                  avisos: widget.avisos,
                  perfil: perfil!,
                ),
        ),
        const SizedBox(height: 32),
        SeccionCuentaAbono(
          cliente: widget.cliente,
          avisos: widget.avisos,
          inicial: cuenta,
        ),
      ],
    ],
  );
}

/// Datos del local: se ven y, con «Editar datos», se cambian (PATCH solo
/// con lo que cambió).
class _SeccionDatos extends StatefulWidget {
  const _SeccionDatos({
    required this.cliente,
    required this.avisos,
    required this.perfil,
  });
  final Cliente cliente;
  final Avisos avisos;
  final PerfilLocal perfil;
  @override
  State<_SeccionDatos> createState() => _SeccionDatosState();
}

class _SeccionDatosState extends State<_SeccionDatos> {
  static const ruta = '/comercio/local';
  late PerfilLocal perfil = widget.perfil;
  final nombre = TextEditingController(),
      direccion = TextEditingController(),
      fono = TextEditingController();
  final focos = {for (final c in camposLocal) c: FocusNode()};
  String comuna = 'TEMUCO';
  String? cierre, inicio, fin;
  bool editando = false, intento = false, guardando = false;
  String? errorGuardar;
  Map<String, String> erroresServidor = {};

  @override
  void initState() {
    super.initState();
    for (final c in [nombre, direccion, fono]) {
      c.addListener(_cambio);
    }
  }

  void _cambio() => setState(() {});

  RevisionLocal get _revision => revisarLocal(
    perfil,
    nombre: nombre.text,
    direccion: direccion.text,
    comuna: comuna,
    telefono: fono.text,
    cierre: cierre,
    inicio: inicio,
    fin: fin,
  );

  void editar() => setState(() {
    nombre.text = perfil.nombreComercial;
    direccion.text = perfil.direccion;
    fono.text = telefonoDeCampo(perfil.telefonoContacto);
    comuna = perfil.comuna;
    cierre = perfil.horaCierre;
    inicio = perfil.inicioRetiro;
    fin = perfil.finRetiro;
    intento = false;
    errorGuardar = null;
    erroresServidor = {};
    editando = true;
    enfocarError(focos['nombreComercial']!);
  });

  Future<void> guardar() async {
    if (guardando) return;
    final v = _revision;
    setState(() {
      intento = true;
      errorGuardar = null;
      erroresServidor = {};
    });
    if (v.errores.isNotEmpty) {
      return enfocarError(
        focos[camposLocal.firstWhere(v.errores.containsKey)]!,
      );
    }
    if (v.cambios.isEmpty) {
      setState(() => editando = false);
      widget.avisos.mostrar(ruta, 'No había cambios que guardar.');
      return;
    }
    setState(() => guardando = true);
    try {
      final nuevo = await widget.cliente.actualizarPerfilLocal(v.cambios);
      if (!mounted) return;
      setState(() {
        perfil = nuevo;
        editando = false;
      });
      widget.avisos.mostrar(ruta, 'Datos del local guardados.');
    } catch (fallo) {
      if (!mounted) return;
      final e = comoErrorApi(fallo);
      final enCampos = erroresLocalServidor(e);
      setState(() {
        erroresServidor = enCampos;
        errorGuardar = e.codigo == 'CAMBIO_RESTRINGIDO' || enCampos.isEmpty
            ? textoError(e)
            : null;
      });
      if (enCampos.isNotEmpty) {
        enfocarError(focos[camposLocal.firstWhere(enCampos.containsKey)]!);
      }
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  void dispose() {
    for (final c in [nombre, direccion, fono]) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => editando ? _formulario() : _datos();

  Widget _datos() {
    final p = perfil;
    return TarjetaSeccion(
      titulo: 'Datos del local',
      children: [
        Dato('Nombre del comercio', [p.nombreComercial]),
        Dato('RUT comercial', [p.rutComercial]),
        Dato('Dirección de retiro', [
          '${p.direccion}, ${comunas[p.comuna] ?? p.comuna}',
        ]),
        Dato('Teléfono de contacto', [telefono(p.telefonoContacto)]),
        Dato('Hora de cierre', [p.horaCierre]),
        Dato('Horario habitual de retiro', [
          '${p.inicioRetiro}–${p.finRetiro}',
        ]),
        if (p.estado != 'ACTIVA')
          Dato('Estado de la cuenta', [estadosCuenta[p.estado] ?? p.estado]),
        const SizedBox(height: 2),
        Boton(
          'Editar datos',
          icono: Lucide.pencil,
          variante: Variante.claro,
          alPulsar: editar,
        ),
      ],
    );
  }

  Widget _formulario() {
    final errores = intento
        ? {..._revision.errores, ...erroresServidor}
        : erroresServidor;
    Widget texto(
      String campo,
      String nombreCampo,
      TextEditingController c, {
      String? ayuda,
      bool corto = false,
      bool soloNumeros = false,
      TextInputType? teclado,
    }) => Campo(
      nombre: nombreCampo,
      ayuda: ayuda,
      error: errores[campo],
      child: CampoTexto(
        controlador: c,
        foco: focos[campo],
        corto: corto,
        soloNumeros: soloNumeros,
        teclado: teclado,
        invalido: errores.containsKey(campo),
        alEnviar: guardar,
      ),
    );
    Widget lista(
      String campo,
      String nombreCampo,
      String? valor,
      List<String> opciones,
      ValueChanged<String> alCambiar, {
      String? ayuda,
      bool activo = true,
    }) => Campo(
      nombre: nombreCampo,
      ayuda: ayuda,
      error: errores[campo],
      child: CampoLista<String>(
        valor: valor != null && opciones.contains(valor) ? valor : null,
        pista: 'Elige la hora',
        opciones: {for (final h in opciones) h: h},
        foco: focos[campo],
        activo: activo,
        invalido: errores.containsKey(campo),
        alCambiar: alCambiar,
      ),
    );

    // Al cambiar el cierre o el inicio, se borra lo que ya no cabe.
    final horasCierre = cuartosDeHora(actual: perfil.horaCierre);
    final horasInicio = cuartosDeHora(
      hasta: cierre,
      actual: perfil.inicioRetiro,
    ).where((h) => cierre == null || h.compareTo(cierre!) < 0).toList();
    final horasFin = inicio == null
        ? <String>[]
        : cuartosDeHora(
            despues: inicio,
            hasta: cierre,
            actual: perfil.finRetiro,
          );
    return TarjetaSeccion(
      titulo: 'Editar datos del local',
      children: [
        Text(
          'La dirección, la comuna y la hora de cierre no se pueden cambiar '
          'con pedidos pendientes de retiro ni con un retiro de fondos en '
          'curso.',
          style: letra(color: textoSuave, alto: 1.6),
        ),
        const SizedBox(height: 28),
        texto('nombreComercial', 'Nombre del comercio', nombre),
        const SizedBox(height: 28),
        texto(
          'direccion',
          'Dirección de retiro',
          direccion,
          ayuda: 'Calle y número, en Temuco o Padre Las Casas.',
        ),
        const SizedBox(height: 28),
        Campo(
          nombre: 'Comuna',
          error: errores['comuna'],
          child: CampoLista<String>(
            valor: comuna,
            opciones: comunas,
            foco: focos['comuna'],
            invalido: errores.containsKey('comuna'),
            alCambiar: (v) => setState(() => comuna = v),
          ),
        ),
        const SizedBox(height: 28),
        CampoCelular(
          nombre: 'Teléfono de contacto',
          controlador: fono,
          foco: focos['telefonoContacto'],
          error: errores['telefonoContacto'],
          alEnviar: guardar,
        ),
        const SizedBox(height: 28),
        lista(
          'horaCierre',
          'Hora de cierre',
          cierre,
          horasCierre,
          (v) => setState(() {
            cierre = v;
            if (inicio != null && inicio!.compareTo(v) >= 0) inicio = null;
            if (fin != null && fin!.compareTo(v) > 0) fin = null;
          }),
          ayuda: 'Formato de 24 horas.',
        ),
        const SizedBox(height: 28),
        lista(
          'horarioHabitualRetiro.inicio',
          'Horario habitual de retiro: desde',
          inicio,
          horasInicio,
          (v) => setState(() {
            inicio = v;
            if (fin != null && fin!.compareTo(v) <= 0) fin = null;
          }),
        ),
        const SizedBox(height: 28),
        lista(
          'horarioHabitualRetiro.fin',
          'Horario habitual de retiro: hasta',
          fin,
          horasFin,
          (v) => setState(() => fin = v),
          ayuda: 'Debe terminar a más tardar a la hora de cierre.',
          activo: inicio != null,
        ),
        const SizedBox(height: 28),
        if (errorGuardar != null) ...[
          MensajeError(errorGuardar),
          const SizedBox(height: 16),
        ],
        Acciones(
          children: [
            Boton(
              guardando ? 'Guardando…' : 'Guardar cambios',
              alPulsar: guardando ? null : guardar,
            ),
            Boton(
              'Cancelar',
              variante: Variante.claro,
              alPulsar: guardando
                  ? null
                  : () => setState(() => editando = false),
            ),
          ],
        ),
      ],
    );
  }
}
