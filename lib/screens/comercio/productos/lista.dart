import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/plantillas.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'piezas_producto.dart';

/// Productos guardados del comercio (#13), con los archivados a pedido.
class ListaProductos extends StatefulWidget {
  const ListaProductos({super.key, required this.cliente});
  final Cliente cliente;
  @override
  State<ListaProductos> createState() => _ListaProductosState();
}

class _ListaProductosState extends State<ListaProductos> {
  bool verArchivados = false, cargando = true;
  List<Plantilla>? lista;
  ErrorApi? error;
  int turno = 0;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  // Si se pide dos veces seguidas, solo cuenta la última respuesta.
  Future<void> cargar() async {
    final mio = ++turno;
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final datos = await widget.cliente.listarPlantillas(
        incluirArchivadas: verArchivados,
      );
      if (mounted && mio == turno) setState(() => lista = datos);
    } catch (fallo) {
      if (mounted && mio == turno) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted && mio == turno) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final encabezado = [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo('Productos guardados', tamano: tamanoTitulo(context)),
          const Bajada(
            'Guarda tus bolsas habituales para publicarlas más rápido. '
            'Guardar no publica nada.',
          ),
        ],
      ),
      Boton(
        'Agregar producto',
        icono: Lucide.plus,
        alPulsar: () => context.go('$productos/nuevo'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ancho: texto y botón en una fila. Angosto: el botón abajo.
        if (MediaQuery.sizeOf(context).width > 1000)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: encabezado[0]),
              const SizedBox(width: 32),
              encabezado[1],
            ],
          )
        else
          Wrap(runSpacing: 16, children: encabezado),
        const SizedBox(height: 24),
        IntrinsicWidth(
          child: Opcion(
            simple: true,
            texto: 'Mostrar también los archivados',
            marcada: verArchivados,
            alPulsar: () {
              setState(() => verArchivados = !verArchivados);
              cargar();
            },
          ),
        ),
        const SizedBox(height: 24),
        EstadoCarga(
          cargando: cargando,
          error: error,
          reintentar: cargar,
          child: lista == null || lista!.isEmpty ? _vacio() : _tarjetas(lista!),
        ),
      ],
    );
  }

  Widget _vacio() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
    decoration: BoxDecoration(
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      children: [
        const Icon(Lucide.package, size: 36, color: verde),
        const SizedBox(height: 16),
        Titulo(
          verArchivados
              ? 'No tienes productos guardados'
              : 'No tienes productos activos',
          tamano: 24,
          nivel: 2,
          alineacion: TextAlign.center,
        ),
        const Bajada(
          'Agrega uno con el contenido, los alérgenos y el valor de tu bolsa.',
        ),
      ],
    ),
  );

  Widget _tarjetas(List<Plantilla> lista) => LayoutBuilder(
    builder: (_, medidas) {
      const minimo = 320.0, espacio = 24.0;
      final columnas = ((medidas.maxWidth + espacio) / (minimo + espacio))
          .floor()
          .clamp(1, 99);
      final ancho = (medidas.maxWidth - espacio * (columnas - 1)) / columnas;
      // Las tarjetas de una misma fila miden lo mismo.
      final filas = [
        for (var i = 0; i < lista.length; i += columnas)
          lista.sublist(i, (i + columnas).clamp(0, lista.length)),
      ];
      return Column(
        children: [
          for (final (n, fila) in filas.indexed) ...[
            if (n > 0) const SizedBox(height: espacio),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, p) in fila.indexed) ...[
                    if (i > 0) const SizedBox(width: espacio),
                    SizedBox(width: ancho, child: _Tarjeta(p)),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.p);
  final Plantilla p;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: p.archivada ? arena : Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconoCategoria(p.categoria),
            const SizedBox(width: 16),
            Expanded(
              // El enlace mide 44 px de alto para pulsarlo fácil; se sube un
              // poco para que el título quede a la altura del icono.
              child: Transform.translate(
                offset: const Offset(0, -9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: TextButton(
                        style: estiloBoton(
                          alto: 44,
                          relleno: EdgeInsets.zero,
                          radioBorde: 4,
                          alineacion: Alignment.centerLeft,
                        ),
                        onPressed: () =>
                            context.go(rutaProducto(p.plantillaId)),
                        child: Text(
                          p.nombre,
                          style: letra(
                            titulo: true,
                            tamano: 20,
                            peso: 700,
                            alto: 1.3,
                            color: verdeOscuro,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      categorias[p.categoria] ?? p.categoria,
                      style: letra(tamano: 15, color: textoSuave),
                    ),
                  ],
                ),
              ),
            ),
            if (p.archivada)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: borde),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Archivado', style: letra(tamano: 14)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(p.descripcionContenido, style: letra(alto: 1.6)),
        const SizedBox(height: 16),
        ListaAlergenos(p.alergenos),
        const SizedBox(height: 16),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Valor de referencia',
                    style: letra(tamano: 15, color: textoSuave),
                  ),
                  Text(
                    pesos(p.valorReferencia),
                    style: letra(
                      tamano: 22,
                      peso: 700,
                      alto: 1.3,
                      color: verdeOscuro,
                    ),
                  ),
                ],
              ),
              if (!p.archivada)
                Boton(
                  'Editar',
                  etiqueta: 'Editar ${p.nombre}',
                  icono: Lucide.pencil,
                  variante: Variante.claro,
                  alPulsar: () =>
                      context.go('${rutaProducto(p.plantillaId)}/editar'),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
