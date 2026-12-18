import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/plantillas.dart';
import '../../../services/plataforma.dart';
import '../../../services/publicaciones.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../productos/piezas_producto.dart' show esNoDisponible, productos;
import 'piezas_bolsa.dart';
import 'revisar.dart';
import 'validacion.dart';

/// Publicar bolsas en dos pasos (RF-08 y RF-09). Con [similarId], el paso 1
/// llega con los datos de otra publicación (#22, RF-10); con [productoId],
/// con ese producto elegido («Usar en una bolsa»).
class PaginaPublicar extends StatefulWidget {
  const PaginaPublicar({
    super.key,
    required this.cliente,
    required this.avisos,
    this.similarId,
    this.productoId,
    this.reloj = DateTime.now,
  });
  final Cliente cliente;
  final Avisos avisos;
  final String? similarId, productoId;
  final DateTime Function() reloj;
  @override
  State<PaginaPublicar> createState() => _PaginaPublicarState();
}

class _PaginaPublicarState extends State<PaginaPublicar> {
  final cantidad = TextEditingController(),
      valor = TextEditingController(),
      precio = TextEditingController();
  late final _textos = {
    'cantidad': cantidad,
    'valorMinimo': valor,
    'precio': precio,
  };
  final focos = {for (final campo in camposPublicacion) campo: FocusNode()};
  final formulario = FormularioPublicacion();
  final arriba = GlobalKey();
  BorradorSimilar? similar;
  HorarioLocal? horario;
  List<Plantilla> activas = const [];
  ErrorApi? error;
  bool cargando = true, revisado = false, revisando = false;

  /// Errores que informó el servidor, por campo.
  Map<String, String> delServidor = const {};
  String? errorGeneral;

  /// Paso 2: resumen del servidor. Null mientras se está en el paso 1.
  Previsualizacion? previa;
  Map<String, dynamic>? cuerpo;

  /// Momento de la última revisión: un horario válido puede vencer mientras
  /// se edita.
  late DateTime ahora = widget.reloj();

  bool get esSimilar => widget.similarId != null;

  @override
  void initState() {
    super.initState();
    for (final c in _textos.values) {
      c.addListener(_copiar);
    }
    cargar();
  }

  void _copiar() {
    if (formulario.cantidad == cantidad.text &&
        formulario.valorMinimo == valor.text &&
        formulario.precio == precio.text) {
      return;
    }
    setState(() {
      formulario
        ..cantidad = cantidad.text
        ..valorMinimo = valor.text
        ..precio = precio.text;
      _cambio();
    });
  }

  /// Al cambiar algo, los avisos del servidor ya no corresponden.
  void _cambio() {
    delServidor = const {};
    errorGeneral = null;
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final id = widget.similarId;
      final datos = await Future.wait<Object?>([
        widget.cliente.listarPlantillas(incluirArchivadas: false),
        widget.cliente.obtenerHorarioLocal(),
        if (id != null) widget.cliente.obtenerBorradorSimilar(id),
      ]);
      if (!mounted) return;
      activas = datos[0] as List<Plantilla>;
      horario = datos[1] as HorarioLocal?;
      ahora = widget.reloj();
      final ids = activas.map((p) => p.plantillaId);
      if (id != null) {
        similar = datos[2] as BorradorSimilar;
        _llenar(FormularioPublicacion.de(similar!, ids));
      } else {
        // RF-08: se sugiere el horario habitual si aún sirve hoy.
        final h = horario;
        final sirve =
            h?.inicio != null &&
            h?.fin != null &&
            h!.fin!.compareTo(horaDeCampo(ahora)) > 0;
        _llenar(
          FormularioPublicacion(
            inicio: sirve ? h.inicio! : '',
            fin: sirve ? h.fin! : '',
          ),
        );
        final elegido = widget.productoId;
        if (elegido != null && ids.contains(elegido)) _elegir(elegido);
      }
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  void _llenar(FormularioPublicacion f) {
    formulario
      ..plantillaId = f.plantillaId
      ..inicio = f.inicio
      ..fin = f.fin;
    cantidad.text = f.cantidad;
    valor.text = f.valorMinimo;
    precio.text = f.precio;
  }

  /// Al elegir un producto se sugiere su valor de referencia (RF-08).
  void _elegir(String id) {
    formulario.plantillaId = id;
    if (valor.text.trim().isEmpty) {
      valor.text = conMiles(
        '${activas.firstWhere((p) => p.plantillaId == id).valorReferencia}',
      );
    }
  }

  Map<String, String> _errores() {
    final locales = validarPublicacion(
      formulario,
      ahora,
      cierre: horario?.cierre,
    );
    return {...delServidor, ...locales};
  }

  void _enfocarPrimero(Map<String, String> errores) {
    final campo = camposPublicacion.firstWhere(
      errores.containsKey,
      orElse: () => '',
    );
    if (campo.isNotEmpty) enfocarError(focos[campo]!);
  }

  Future<void> revisar() async {
    if (revisando) return;
    ahora = widget.reloj();
    final errores = validarPublicacion(
      formulario,
      ahora,
      cierre: horario?.cierre,
    );
    setState(() {
      revisado = true;
      _cambio();
    });
    if (errores.isNotEmpty) return _enfocarPrimero(errores);

    final datos = formulario.cuerpo(ahora);
    setState(() => revisando = true);
    try {
      final resultado = await widget.cliente.previsualizarPublicacion(datos);
      if (!mounted) return;
      setState(() {
        previa = resultado;
        cuerpo = datos;
      });
      _subir();
    } catch (fallo) {
      if (mounted) _mostrarFallo(comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => revisando = false);
    }
  }

  /// Muestra un error del servidor en el paso 1, junto a su campo.
  void _mostrarFallo(ErrorApi e) {
    final campos = erroresDelServidor(e, cierre: horario?.cierre);
    setState(() {
      previa = null;
      delServidor = campos ?? const {};
      errorGeneral = campos == null ? e.mensaje : null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (campos != null) {
        _enfocarPrimero(campos);
      } else {
        _subir();
      }
    });
  }

  /// Al cambiar de paso se muestra el comienzo de la página.
  void _subir() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final destino = arriba.currentContext;
    if (destino != null && destino.mounted) {
      Scrollable.ensureVisible(destino);
    }
  });

  void _publicada(PublicacionComercio p) {
    final n = p.conteo.total;
    final ruta = rutaBolsa(p.publicacionId);
    context.go(ruta);
    widget.avisos.mostrar(
      ruta,
      n == 1
          ? 'Tu bolsa ya está publicada.'
          : 'Tus $n bolsas ya están publicadas.',
    );
  }

  @override
  void dispose() {
    for (final c in _textos.values) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && esSimilar && esNoDisponible(error!.estado)) {
      return const PublicacionNoDisponible();
    }
    if (!cargando && error == null && activas.isEmpty) {
      return MensajePagina(
        titulo: 'Primero guarda un producto',
        detalle:
            'Las bolsas se publican desde un producto guardado, con su '
            'contenido y alérgenos.',
        icono: Lucide.package,
        children: [
          Boton(
            'Agregar producto',
            alPulsar: () => context.go('$productos/nuevo'),
          ),
        ],
      );
    }
    final p = previa, c = cuerpo;
    return EstadoCarga(
      cargando: cargando,
      error: error,
      reintentar: cargar,
      child: KeyedSubtree(
        key: arriba,
        child: p != null && c != null
            ? PasoRevisar(
                cliente: widget.cliente,
                previa: p,
                cuerpo: c,
                editar: () {
                  setState(() => previa = null);
                  _subir();
                },
                publicada: _publicada,
                rechazada: _mostrarFallo,
              )
            : cargando || error != null
            ? const SizedBox.shrink()
            : _paso1(context),
      ),
    );
  }

  Widget _paso1(BuildContext context) {
    final s = similar;
    final todos = _errores();
    // Antes de revisar solo se avisa lo que no se pudo copiar.
    final errores = revisado
        ? todos
        : {
            'plantillaId': ?(s == null ? null : todos['plantillaId']),
            if (s != null && !s.horarioValido) 'fin': ?todos['fin'],
          };
    final calculo = resumenPublicacion(formulario);
    final original =
        s == null ||
        activas.any((p) => p.plantillaId == s.borrador.plantillaId);
    final cierre = horario?.cierre;
    final fin = leerHora(formulario.fin);
    final limite = cierre != null && fin != null && !errores.containsKey('fin')
        ? limiteRetiro(fin, cierre)
        : null;

    Widget texto(
      String campo,
      String nombre, {
      required String pista,
      bool corto = false,
      bool pesos = false,
      bool activo = true,
    }) => Campo(
      nombre: nombre,
      error: errores[campo],
      child: CampoTexto(
        controlador: _textos[campo]!,
        foco: focos[campo],
        corto: corto,
        soloNumeros: !pesos,
        pesos: pesos,
        soloLectura: !activo,
        pista: pista,
        invalido: errores.containsKey(campo),
        alEnviar: revisar,
      ),
    );

    Widget hora(
      String campo,
      String nombre,
      List<String> opciones, {
      bool activo = true,
    }) => Campo(
      nombre: nombre,
      error: errores[campo],
      child: CampoLista<String>(
        valor: leerHora(campo == 'inicio' ? formulario.inicio : formulario.fin),
        activo: activo,
        pista: activo ? 'Elige una hora' : 'Primero elige el inicio',
        corto: false,
        foco: focos[campo],
        invalido: errores.containsKey(campo),
        opciones: {for (final h in opciones) h: h},
        alCambiar: (v) => setState(() {
          if (campo == 'inicio') {
            formulario.inicio = v;
            // Un fin que ya no queda después del nuevo inicio se borra.
            final fin = leerHora(formulario.fin);
            if (fin != null && fin.compareTo(v) <= 0) formulario.fin = '';
          } else {
            formulario.fin = v;
          }
          _cambio();
        }),
      ),
    );

    final inicio = leerHora(formulario.inicio);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Volver('Bolsas', bolsas),
        Text(
          Plataforma.movil ? 'Paso 1 de 2' : '1 DE 2',
          style: letra(color: cafe, peso: 650, alto: 1.6),
        ),
        Titulo(
          esSimilar ? 'Crear una bolsa similar' : 'Crear una bolsa',
          tamano: tamanoTitulo(context),
        ),
        Bajada(
          esSimilar
              ? 'Copiamos los datos de tu publicación anterior para hoy. '
                    'Revísalos y cambia lo que necesites.'
              : 'Elige un producto guardado y define cuántas bolsas, su '
                    'precio y el horario de retiro de hoy.',
        ),
        Formulario(
          children: [
            Campo(
              nombre: 'Producto guardado',
              ayuda: original
                  ? null
                  : 'El producto original ya no está disponible.',
              error: errores['plantillaId'],
              child: CampoLista<String>(
                valor: formulario.plantillaId.isEmpty
                    ? null
                    : formulario.plantillaId,
                pista: 'Elige un producto',
                corto: false,
                foco: focos['plantillaId'],
                invalido: errores.containsKey('plantillaId'),
                opciones: {for (final p in activas) p.plantillaId: p.nombre},
                alCambiar: (v) => setState(() {
                  _elegir(v);
                  _cambio();
                }),
              ),
            ),
            texto(
              'cantidad',
              'Cantidad de bolsas',
              pista: 'Ej.: 5',
              corto: true,
            ),
            Pares(
              children: [
                texto(
                  'valorMinimo',
                  'Valor normal',
                  pista: 'Ej.: 6.000',
                  pesos: true,
                ),
                texto(
                  'precio',
                  'Precio de venta',
                  pista: leerPesos(formulario.valorMinimo) == null
                      ? 'Primero el valor normal'
                      : 'Ej.: 2.990',
                  pesos: true,
                  activo: leerPesos(formulario.valorMinimo) != null,
                ),
              ],
            ),
            Text(
              'Valor normal: lo que vale el contenido de una bolsa. El precio '
              'de venta es como máximo la mitad.',
              style: letra(color: textoSuave, alto: 1.6),
            ),
            Pares(
              children: [
                hora(
                  'inicio',
                  'Retiro desde',
                  horasInicio(ahora, cierre: cierre, actual: inicio),
                ),
                hora(
                  'fin',
                  'Retiro hasta',
                  horasFin(
                    ahora,
                    cierre: cierre,
                    inicio: inicio,
                    actual: leerHora(formulario.fin),
                  ),
                  activo: inicio != null,
                ),
              ],
            ),
            if (cierre != null)
              Text(
                'Tu local cierra a las $cierre (Perfil del local). El retiro '
                'debe terminar antes.',
                style: letra(color: textoSuave, alto: 1.6),
              ),
            if (calculo != null)
              Cifras(
                children: [
                  Cifra('Descuento', '${calculo.descuento} %'),
                  Cifra('Total si se retiran todas', pesos(calculo.total)),
                  if (limite != null) Cifra('Límite de retiro', limite),
                ],
              ),
            MensajeError(errorGeneral),
            Acciones(
              children: [
                Boton(
                  revisando ? 'Revisando…' : 'Revisar publicación',
                  alPulsar: revisando ? null : revisar,
                ),
                Boton(
                  'Cancelar',
                  variante: Variante.claro,
                  alPulsar: () => context.go(bolsas),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
