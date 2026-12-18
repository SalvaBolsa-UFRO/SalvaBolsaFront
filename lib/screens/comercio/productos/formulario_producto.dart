import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/plantilla.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/plantillas.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/piezas.dart';
import '../../../app/tema.dart';
import 'piezas_producto.dart';
import 'validacion.dart';

/// Guarda un producto nuevo (#14) o, si recibe un id, edita uno (#16).
class FormularioProductoPagina extends StatefulWidget {
  const FormularioProductoPagina({
    super.key,
    required this.cliente,
    required this.avisos,
    this.id,
  });
  final Cliente cliente;
  final Avisos avisos;
  final String? id;
  @override
  State<FormularioProductoPagina> createState() => _EstadoFormulario();
}

class _EstadoFormulario extends State<FormularioProductoPagina> {
  final nombre = TextEditingController(),
      descripcion = TextEditingController(),
      valor = TextEditingController();
  // Un foco por campo, en el orden de la página.
  final focos = {
    for (final campo in [
      'nombre',
      'categoria',
      'descripcion',
      'alergenos',
      'valor',
    ])
      campo: FocusNode(),
  };
  final formulario = FormularioProducto();
  Plantilla? original;
  ErrorApi? errorCarga;
  bool cargando = false, intento = false, guardando = false;
  String? errorGuardar;

  bool get editando => widget.id != null;

  @override
  void initState() {
    super.initState();
    for (final c in [nombre, descripcion, valor]) {
      c.addListener(_copiar);
    }
    if (editando) cargar();
  }

  void _copiar() => setState(() {
    formulario
      ..nombre = nombre.text
      ..descripcion = descripcion.text
      ..valor = valor.text;
  });

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      errorCarga = null;
    });
    try {
      final p = await widget.cliente.obtenerPlantilla(widget.id!);
      if (!mounted) return;
      final f = FormularioProducto.de(p);
      setState(() {
        original = p;
        formulario
          ..categoria = f.categoria
          ..alergenos = f.alergenos;
      });
      nombre.text = f.nombre;
      descripcion.text = f.descripcion;
      valor.text = conMiles(f.valor.replaceAll(RegExp(r'\D'), ''));
    } catch (fallo) {
      if (mounted) setState(() => errorCarga = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  Future<void> guardar() async {
    if (guardando) return;
    final validacion = validarProducto(formulario);
    setState(() {
      intento = true;
      errorGuardar = null;
    });
    final datos = validacion.datos;
    if (datos == null) {
      // Lleva al primer campo con error.
      final primero = focos.keys.firstWhere(validacion.errores.containsKey);
      enfocarError(focos[primero]!);
      return;
    }
    setState(() => guardando = true);
    try {
      final guardado = editando
          ? await widget.cliente.editarPlantilla(widget.id!, datos)
          : await widget.cliente.crearPlantilla(datos);
      if (!mounted) return;
      final destino = rutaProducto(guardado.plantillaId);
      context.go(destino);
      widget.avisos.mostrar(
        destino,
        editando ? 'Cambios guardados.' : 'Producto guardado.',
      );
    } catch (fallo) {
      if (mounted) {
        setState(() {
          errorGuardar = comoErrorApi(fallo).mensaje;
          guardando = false;
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in [nombre, descripcion, valor]) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (errorCarga != null && esNoDisponible(errorCarga!.estado)) {
      return const ProductoNoDisponible();
    }
    return EstadoCarga(
      cargando: cargando,
      error: errorCarga,
      reintentar: cargar,
      child: editando && original == null
          ? const SizedBox.shrink()
          : _pagina(context),
    );
  }

  Widget _pagina(BuildContext context) {
    final volver = editando ? rutaProducto(widget.id!) : productos;
    final errores = intento
        ? validarProducto(formulario).errores
        : const <String, String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Volver(editando ? 'Volver al producto' : 'Productos guardados', volver),
        Titulo(
          editando ? 'Editar producto' : 'Guardar producto',
          tamano: tamanoTitulo(context),
        ),
        if (original?.archivada ?? false)
          const Bajada('Está archivado y ya no se puede editar.')
        else ...[
          Bajada(
            '${editando ? 'Los cambios no afectan a las bolsas ya publicadas.' : 'Guardarlo no publica bolsas.'}'
            ' Todos los campos son obligatorios.',
          ),
          Formulario(
            children: [
              Campo(
                nombre: 'Nombre',
                ayuda: '${largo(formulario.nombre)} de $maxNombre caracteres',
                error: errores['nombre'],
                child: CampoTexto(
                  controlador: nombre,
                  foco: focos['nombre'],
                  invalido: errores.containsKey('nombre'),
                  alEnviar: guardar,
                ),
              ),
              RadioGroup<String>(
                groupValue: formulario.categoria,
                onChanged: (v) => setState(() => formulario.categoria = v),
                child: Grupo(
                  titulo: 'Categoría',
                  error: errores['categoria'],
                  children: [
                    for (final (i, MapEntry(:key, :value))
                        in categorias.entries.indexed)
                      Opcion(
                        texto: value,
                        valorRadio: key,
                        marcada: formulario.categoria == key,
                        foco: i == 0 ? focos['categoria'] : null,
                        invalido: errores.containsKey('categoria'),
                        icono: IconoCategoria(
                          key,
                          fondo: formulario.categoria == key
                              ? Colors.white
                              : verdeSuave,
                        ),
                        alPulsar: () =>
                            setState(() => formulario.categoria = key),
                      ),
                  ],
                ),
              ),
              Campo(
                nombre: 'Contenido posible',
                ayuda:
                    'Ejemplos de lo que puede traer. '
                    '${largo(formulario.descripcion)} de $maxDescripcion caracteres',
                error: errores['descripcion'],
                child: CampoTexto(
                  controlador: descripcion,
                  foco: focos['descripcion'],
                  lineas: 3,
                  invalido: errores.containsKey('descripcion'),
                ),
              ),
              Grupo(
                titulo: 'Alérgenos',
                error: errores['alergenos'],
                children: [
                  for (final (i, MapEntry(:key, :value))
                      in alergenos.entries.indexed)
                    Opcion(
                      texto: value,
                      marcada: formulario.alergenos.contains(key),
                      foco: i == 0 ? focos['alergenos'] : null,
                      invalido: errores.containsKey('alergenos'),
                      alPulsar: () => setState(
                        () => formulario.alergenos = alternarAlergeno(
                          formulario.alergenos,
                          key,
                        ),
                      ),
                    ),
                ],
              ),
              Campo(
                nombre: 'Valor de referencia',
                ayuda: 'Se sugerirá como valor mínimo garantizado al publicar.',
                error: errores['valor'],
                child: CampoTexto(
                  controlador: valor,
                  foco: focos['valor'],
                  corto: true,
                  pesos: true,
                  pista: 'Ej.: 6.000',
                  invalido: errores.containsKey('valor'),
                  alEnviar: guardar,
                ),
              ),
              if (errorGuardar != null) MensajeError(errorGuardar),
              Acciones(
                children: [
                  Boton(
                    guardando ? 'Guardando…' : 'Guardar producto',
                    alPulsar: guardando ? null : guardar,
                  ),
                  Boton(
                    'Cancelar',
                    variante: Variante.claro,
                    alPulsar: () => context.go(volver),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}
