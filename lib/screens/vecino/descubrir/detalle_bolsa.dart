import 'dart:async';

import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/rutas.dart';
import '../../../app/tema.dart';
import '../../../models/detalle_bolsa.dart';
import '../../../models/plantilla.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/descubrir.dart';
import '../../../services/formato.dart';
import '../../../services/ubicacion/recordada.dart';
import '../../../widgets/accion_movil.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/icono_categoria.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/lista_alergenos.dart';
import '../../../widgets/piezas.dart';
import '../compra/boton_agregar.dart';
import 'filtros.dart';

/// Detalle de una bolsa (RF-19, P-03). Pública: la ven el visitante y el
/// vecino; un comercio la ve sin el botón de compra.
class PaginaDetalleBolsa extends StatefulWidget {
  const PaginaDetalleBolsa({
    super.key,
    required this.cliente,
    required this.id,
    required this.rol,
    this.filtros = const FiltrosDescubrir(),
  });
  final Cliente cliente;
  final String id;
  final String? rol;

  /// Búsqueda de Descubrir desde la que se llegó: su comuna sirve para la
  /// distancia y el enlace "Volver" regresa a ella.
  final FiltrosDescubrir filtros;
  @override
  State<PaginaDetalleBolsa> createState() => _PaginaDetalleBolsaState();
}

class _PaginaDetalleBolsaState extends State<PaginaDetalleBolsa> {
  DetalleBolsa? bolsa;
  ErrorApi? error;
  bool cargando = true;

  /// Avisa cuando termina el horario de venta mientras se mira la página.
  Timer? cierre;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  @override
  void dispose() {
    cierre?.cancel();
    super.dispose();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      // Misma distancia que en Descubrir: la ubicación que se usó allí o, si
      // ya hay permiso, la actual. Una comuna elegida no se cambia por el
      // GPS. Sin ubicación, el vecino queda con la comuna de su perfil.
      final comuna = widget.rol == 'VECINO' ? null : widget.filtros.comuna;
      final posicion = await UbicacionRecordada.sinPreguntar(
        siNoHay: comuna == null,
      );
      if (!mounted) return;
      final b = await widget.cliente.obtenerDetalleBolsa(
        widget.id,
        posicion: posicion,
        comuna: comuna,
      );
      if (!mounted) return;
      setState(() => bolsa = b);
      cierre?.cancel();
      final falta = b.ventana.fin.difference(clock.now());
      if (!falta.isNegative) {
        cierre = Timer(falta, () {
          if (mounted) setState(() {});
        });
      }
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  String get volver {
    final consulta = widget.filtros.escribir();
    return Uri(
      path: descubrir,
      queryParameters: consulta.isEmpty ? null : consulta,
    ).toString();
  }

  @override
  Widget build(BuildContext context) {
    final e = error;
    final fija = AccionMovil.disponible(context);
    // El id mal escrito (400) y el que no existe (404) se ven igual.
    if (!cargando && e != null && (e.estado == 400 || e.estado == 404)) {
      return AccionMovil.fijar(
        context,
        accion: null,
        child: MensajePagina(
          titulo: 'No encontramos esta bolsa',
          detalle: 'Puede que la dirección esté mal o que ya no se publique.',
          icono: Lucide.searchX,
          children: [
            Boton('Descubrir bolsas', alPulsar: () => context.go(volver)),
          ],
        ),
      );
    }
    final b = bolsa;
    final lista = !cargando && e == null && b != null;
    return AccionMovil.fijar(
      context,
      accion: fija && lista && _puedeAgregar(b) ? _agregar(b) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Volver('Volver a Descubrir', volver),
          if (lista)
            _contenido(context, b, mostrarAccion: !fija)
          else ...[
            Titulo(paginas['$descubrir/:id']!, tamano: tamanoTitulo(context)),
            const SizedBox(height: 28),
            EstadoCarga(
              cargando: cargando,
              error: e,
              reintentar: cargar,
              child: const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }

  bool _ventaCerrada(DetalleBolsa b) =>
      !b.agregable || !clock.now().isBefore(b.ventana.fin);

  bool _puedeAgregar(DetalleBolsa b) =>
      !b.agotada && !_ventaCerrada(b) && widget.rol != 'COMERCIANTE';

  Widget _agregar(DetalleBolsa b) => BotonAgregar(
    key: ValueKey(b.publicacionId),
    cliente: widget.cliente,
    rol: widget.rol,
    publicacionId: b.publicacionId,
    etiqueta: '${b.nombre}, ${b.nombreComercial}',
    alAgotarse: () => setState(() => bolsa = b.sinStock()),
  );

  Widget _contenido(
    BuildContext context,
    DetalleBolsa b, {
    required bool mostrarAccion,
  }) {
    final ancho = MediaQuery.sizeOf(context).width >= 960;
    final info = _informacion(b);
    final compra = _compra(b, mostrarAccion: mostrarAccion);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Row(
            children: [
              IconoCategoria(b.categoria),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  categorias[b.categoria] ?? b.categoria,
                  style: letra(tamano: 15, color: textoSuave),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Titulo(b.nombre, tamano: tamanoTitulo(context)),
        Bajada(b.nombreComercial),
        const SizedBox(height: 28),
        if (ancho)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: info),
              const SizedBox(width: 32),
              Expanded(flex: 2, child: compra),
            ],
          )
        else ...[
          compra,
          const SizedBox(height: 28),
          info,
        ],
      ],
    );
  }

  Widget _informacion(DetalleBolsa b) {
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.6);
    final comuna = comunas[b.comuna] ?? b.comuna;
    final cierreLocal = b.corteCierre == null
        ? ''
        : ' El local cierra a las ${hora(b.corteCierre!)}.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Seccion(
          titulo: 'Qué puede traer',
          children: [
            Text(b.descripcionContenido, style: letra(alto: 1.6)),
            const SizedBox(height: 16),
            Text(
              'Alérgenos',
              style: letra(tamano: 15, peso: 650, color: texto),
            ),
            const SizedBox(height: 6),
            if (b.alergenos.isEmpty)
              Text('El comercio no informó alérgenos.', style: suave)
            else
              ListaAlergenos(b.alergenos),
          ],
        ),
        const SizedBox(height: 20),
        _Seccion(
          titulo: 'Dónde y cuándo retirar',
          children: [
            _Dato(
              Lucide.store,
              '${b.nombreComercial} · ${b.direccion}, $comuna'
              '${b.distanciaMetros == null ? '' : ' · a ${distancia(b.distanciaMetros!)}'}',
            ),
            const SizedBox(height: 8),
            _Dato(
              Lucide.clock,
              'Retiro ${ventanaRetiro(b.ventana.inicio, b.ventana.fin)}, a '
              'más tardar a las ${hora(b.ventana.limiteRetiro)}.$cierreLocal',
            ),
          ],
        ),
        const SizedBox(height: 20),
        _Seccion(
          titulo: 'Antes de comprar',
          children: [
            for (final (i, aviso) in [
              b.avisos.contenidoSorpresa,
              b.avisos.reglaNoRetiro,
              b.avisos.sinCancelacion,
            ].indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              _Dato(Lucide.triangleAlert, aviso),
            ],
          ],
        ),
      ],
    );
  }

  Widget _compra(DetalleBolsa b, {required bool mostrarAccion}) {
    final cerrada = _ventaCerrada(b);
    final estado = b.agotada
        ? 'Esta bolsa se agotó.'
        : cerrada
        ? 'La venta de esta bolsa terminó.'
        : null;
    final fila = letra(alto: 1.6);
    Widget monto(String nombre, String valor, {String? leer}) => MergeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(nombre, style: fila)),
          Text(
            valor,
            semanticsLabel: leer,
            style: letra(peso: 650, alto: 1.6, color: texto),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              children: [
                Text(
                  pesos(b.precioRemate),
                  semanticsLabel: 'Precio ${pesos(b.precioRemate)}',
                  style: letra(tamano: 32, peso: 700, color: cafe, alto: 1.3),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: naranja,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '−${b.descuentoPorcentaje} %',
                    semanticsLabel: '${b.descuentoPorcentaje} % de descuento',
                    style: letra(peso: 650, color: texto),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          monto('Valor mínimo garantizado', pesos(b.valorMinimoGarantizado)),
          monto('Ahorras al menos', pesos(b.ahorroMinimo)),
          monto(
            'Disponibles',
            b.agotada ? 'Ninguna' : quedan(b.bolsasDisponibles),
          ),
          if (mostrarAccion || estado != null) const SizedBox(height: 20),
          if (estado != null)
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: arena,
                  borderRadius: BorderRadius.circular(radio),
                ),
                child: Text(estado, style: letra(peso: 650, alto: 1.6)),
              ),
            )
          else if (mostrarAccion && widget.rol != 'COMERCIANTE')
            _agregar(b),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.children});
  final String titulo;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Titulo(titulo, tamano: 22, nivel: 2, alto: 1.3),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.texto);
  final IconData icono;
  final String texto;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Icon(icono, size: 18, color: textoSuave),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            texto,
            style: letra(tamano: 15, color: textoSuave, alto: 1.6),
          ),
        ),
      ],
    ),
  );
}
