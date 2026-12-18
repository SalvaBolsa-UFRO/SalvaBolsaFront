import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/compra.dart';
import '../../../models/pedido.dart';
import '../../../services/cliente.dart';
import '../../../services/compra.dart';
import '../../../services/descubrir.dart';
import '../../../services/formato.dart';
import '../../../services/pasarela/pasarela.dart';
import '../../../services/plataforma.dart';
import '../../../widgets/accion_movil.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../rescates/reglas_rescates.dart';
import 'carrito.dart';
import 'cuenta_regresiva.dart';
import 'reglas_compra.dart';

/// Al volver del carrito se conserva la aceptación solo para la misma compra.
class MarcasPago {
  final _aceptadas = <String, String>{};

  bool acepta(String pedidoId, String detalle) =>
      _aceptadas[pedidoId] == detalle;

  void alternar(String pedidoId, String detalle) {
    if (acepta(pedidoId, detalle)) {
      _aceptadas.remove(pedidoId);
    } else {
      _aceptadas[pedidoId] = detalle;
    }
  }
}

/// Paso 2 de 2 (RF-21, P-05): información previa a la compra (IU-06), la
/// aceptación de cada condición (RNF-40) y la salida a la pasarela.
class PaginaPago extends StatefulWidget {
  const PaginaPago({
    super.key,
    required this.cliente,
    required this.pedidoId,
    required this.marcas,
  });
  final Cliente cliente;
  final String pedidoId;
  final MarcasPago marcas;
  @override
  State<PaginaPago> createState() => _PaginaPagoState();
}

class _PaginaPagoState extends State<PaginaPago> {
  Carrito? carrito;
  ErrorApi? error;
  bool cargando = true, pagando = false, vencida = false;
  String? errorMarcas, errorPago;
  Duration desfase = Duration.zero;

  /// Nombre de cada bolsa con sus alérgenos; null si no se pudieron leer.
  List<(String, List<String>)>? alergenosDeclarados;

  /// Se conserva mientras no haya una respuesta definitiva, para que un
  /// reintento no cree otro cobro.
  String? clave;
  final focoMarcas = FocusNode(debugLabel: 'Condiciones');

  /// En el teléfono la pasarela se abre fuera de la app: al volver a primer
  /// plano se muestra el resultado del pedido, que consulta su estado.
  AppLifecycleListener? vuelta;

  String detalleCompra(Pedido p) => [
    p.direccion,
    for (final item in p.items)
      '${item.itemId} ${item.nombre} ${item.precioRemate}',
    ...condiciones(p),
  ].join('\n');

  Pedido? get pedido {
    for (final p in carrito?.pedidos ?? const <Pedido>[]) {
      if (p.pedidoId == widget.pedidoId) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    cargar();
  }

  @override
  void dispose() {
    vuelta?.dispose();
    focoMarcas.dispose();
    super.dispose();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final c = await widget.cliente.obtenerCarrito();
      final declarados = await _alergenos(c);
      if (mounted) {
        setState(() {
          carrito = c;
          alergenosDeclarados = declarados;
          desfase = c.horaServidor.difference(clock.now());
        });
      }
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  /// Alérgenos declarados de cada bolsa del pedido, en el orden de sus
  /// bolsas (#26). Si falta uno, null: se muestra el aviso general.
  Future<List<(String, List<String>)>?> _alergenos(Carrito c) async {
    final p = c.pedidos.where((x) => x.pedidoId == widget.pedidoId);
    if (p.isEmpty) return null;
    final items = p.first.items;
    if (items.isEmpty || items.any((i) => i.publicacionId == null)) {
      return null;
    }
    try {
      final ids = {for (final i in items) i.publicacionId!};
      final detalles = await Future.wait([
        for (final id in ids) widget.cliente.obtenerDetalleBolsa(id),
      ]);
      final porId = {for (final d in detalles) d.publicacionId: d.alergenos};
      if (!ids.every(porId.containsKey)) return null;
      // Una línea por publicación, aunque se lleven dos bolsas iguales.
      final vistas = <String>{};
      return [
        for (final i in items)
          if (vistas.add(i.publicacionId!)) (i.nombre, porId[i.publicacionId]!),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<void> pagar(Pedido p) async {
    if (pagando) return;
    if (!widget.marcas.acepta(p.pedidoId, detalleCompra(p))) {
      setState(
        () => errorMarcas = 'Acepta las condiciones de compra para continuar.',
      );
      enfocarError(focoMarcas);
      final condiciones = focoMarcas.context;
      if (Plataforma.movil && condiciones != null) {
        await Scrollable.ensureVisible(condiciones, alignment: .12);
      }
      return;
    }
    setState(() {
      pagando = true;
      errorMarcas = errorPago = null;
    });
    final miClave = clave ??= nuevaClave();
    try {
      final sesion = await widget.cliente.iniciarPago(
        p.pedidoId,
        miClave,
        '${origenWeb()}${rutaResultado(p.pedidoId)}',
      );
      if (!urlSegura(sesion.urlPago)) {
        throw const ErrorApi(
          0,
          'RESPUESTA_INVALIDA',
          'No se pudo abrir la pasarela de pago.',
        );
      }
      // Se queda en "Abriendo la pasarela…" mientras el navegador sale.
      if (!await irAPasarela(sesion.urlPago)) {
        // Estado 0: al reintentar se usa la misma clave y la misma sesión.
        throw const ErrorApi(
          0,
          'PASARELA_NO_ABRE',
          'No se pudo abrir la pasarela de pago. Revisa que el teléfono '
              'tenga un navegador e inténtalo de nuevo.',
        );
      }
      if (Plataforma.movil) {
        // Solo cuenta como vuelta de la pasarela si la app llegó a
        // ocultarse: la cortina de notificaciones también la reanuda.
        var salio = false;
        vuelta ??= AppLifecycleListener(
          onHide: () => salio = true,
          onResume: () {
            if (salio && mounted) context.go(rutaResultado(p.pedidoId));
          },
        );
      }
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      if (!mounted) return;
      setState(() {
        pagando = false;
        if (!mismaClave(e)) clave = null;
        if (e.codigo == 'RETENCION_VENCIDA') vencida = true;
        errorPago = mensajeCompra(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final fija = AccionMovil.disponible(context);
    return AccionMovil.fijar(
      context,
      accion: fija && !cargando && error == null && p != null
          ? _botonPago(p)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Volver('Volver al carrito', rutaCarrito),
          const Paso(2),
          if (!fija) Titulo('Pagar tu pedido', tamano: tamanoTitulo(context)),
          const Bajada(
            'Revisa tu pedido y las condiciones de compra antes de pagar.',
          ),
          const SizedBox(height: 28),
          EstadoCarga(
            cargando: cargando,
            error: error,
            reintentar: cargar,
            child: carrito == null
                ? const SizedBox.shrink()
                : p == null
                ? _sinPedido()
                : _contenido(p, mostrarAccion: !fija),
          ),
        ],
      ),
    );
  }

  Widget _botonPago(Pedido p) => Boton(
    pagando ? 'Abriendo la pasarela…' : 'Pagar ${pesos(p.total)}',
    icono: Lucide.creditCard,
    ancho: true,
    alPulsar: pagando || vencida ? null : () => pagar(p),
  );

  Widget _sinPedido() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Titulo('Este pedido ya no está en tu carrito', tamano: 24, nivel: 2),
        const SizedBox(height: 8),
        Text(
          'Puede que ya lo hayas pagado o que se haya acabado el tiempo para '
          'pagar. Revisa Mis rescates.',
          style: letra(alto: 1.6),
        ),
        const SizedBox(height: 16),
        Acciones(
          children: [
            Boton(
              'Ir a Mis rescates',
              alPulsar: () => context.go(rutaRescates),
            ),
            Boton(
              'Volver al carrito',
              variante: Variante.claro,
              alPulsar: () => context.go(rutaCarrito),
            ),
          ],
        ),
      ],
    ),
  );

  List<String> condiciones(Pedido p) {
    final minimo = p.items.fold(0, (a, i) => a + i.valorMinimoGarantizado);
    final ahorro = minimo - p.total;
    final limite = hora(p.limiteRetiro);
    final cierre = p.corteCierre == null ? '' : ' (${hora(p.corteCierre!)})';
    // Texto de cada condición, en el orden de IU-06.
    return [
      'El contenido exacto es sorpresa; se garantiza el valor mínimo '
          'informado.',
      textoAlergenos(alergenosDeclarados),
      'Valor mínimo garantizado: ${pesos(minimo)}. Ahorras al menos '
          '${pesos(ahorro < 0 ? 0 : ahorro)}.',
      'Retiras el ${ventanaRetiro(p.inicio, p.fin)}, a más tardar a las '
          '$limite.',
      'Si no retiras antes de las $limite, al cierre del local$cierre '
          'se reembolsa el 30 % y el producto se descarta.',
      'Una vez pagada, la compra no puede cancelarse.',
      'Pagarás ${pesos(p.total)} en total.',
    ];
  }

  Widget _contenido(Pedido p, {required bool mostrarAccion}) {
    final c = carrito!;
    final detalle = detalleCompra(p);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 780),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p.retencionExpiraEn != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Retencion(
                hasta: p.retencionExpiraEn!,
                desfase: desfase,
                retenidas: c.bolsasRetenidas,
                maximo: c.maxBolsasRetenidas,
                alTerminar: () => setState(() => vencida = true),
              ),
            ),
          Formulario(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Titulo(p.nombreComercial, tamano: 22, nivel: 2),
                  Text(
                    'Pedido ${p.numeroPedido}',
                    style: letra(tamano: 15, color: textoSuave, alto: 1.6),
                  ),
                  const SizedBox(height: 12),
                  DatosRetiro(p),
                  const SizedBox(height: 12),
                  for (final item in p.items)
                    MergeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(item.nombre, style: letra(alto: 1.6)),
                          ),
                          Text(
                            pesos(item.precioRemate),
                            style: letra(alto: 1.6),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Grupo(
                titulo: 'Condiciones de compra',
                unaColumna: true,
                error: errorMarcas,
                children: [
                  for (final texto in condiciones(p))
                    Text(texto, style: letra(alto: 1.45)),
                  Opcion(
                    foco: focoMarcas,
                    texto: 'He leído y acepto todas las condiciones de compra',
                    marcada: widget.marcas.acepta(p.pedidoId, detalle),
                    invalido: errorMarcas != null,
                    alPulsar: () {
                      if (pagando || vencida) return;
                      setState(() {
                        widget.marcas.alternar(p.pedidoId, detalle);
                        errorMarcas = null;
                      });
                    },
                  ),
                ],
              ),
              MergeSemantics(
                child: Wrap(
                  spacing: 16,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Total a pagar', style: letra(alto: 1.6)),
                    Text(
                      pesos(p.total),
                      style: letra(tamano: 26, peso: 700, alto: 1.3),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mostrarAccion) ...[
                    _botonPago(p),
                    const SizedBox(height: 8),
                  ],
                  MensajeError(
                    vencida && errorPago == null
                        ? 'Se acabó el tiempo para pagar y las bolsas '
                              'volvieron a la venta.'
                        : errorPago,
                  ),
                  if (vencida) ...[
                    const SizedBox(height: 8),
                    Boton(
                      'Descubrir bolsas',
                      variante: Variante.claro,
                      alPulsar: () => context.go('/vecino/descubrir'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Pagarás en la pasarela de pago. SalvaBolsa no recibe '
                    'los datos de tu tarjeta.',
                    style: letra(tamano: 15, color: textoSuave, alto: 1.6),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
