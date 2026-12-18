import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/pedido.dart';
import '../../../services/cliente.dart';
import '../../../services/compra.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../rescates/reglas_rescates.dart';
import 'reglas_compra.dart';

/// Cada cuánto se consulta el pedido mientras la pasarela confirma, y
/// cuántas veces antes de dejar que el vecino actualice a mano.
const esperaConsulta = Duration(seconds: 2);
const consultasMaximas = 15;

/// Página de vuelta desde la pasarela. El pago se confirma solo con el
/// evento firmado (RF-21): aquí se consulta el pedido hasta saber cómo
/// terminó.
class PaginaResultadoPago extends StatefulWidget {
  const PaginaResultadoPago({
    super.key,
    required this.cliente,
    required this.pedidoId,
  });
  final Cliente cliente;
  final String pedidoId;
  @override
  State<PaginaResultadoPago> createState() => _PaginaResultadoPagoState();
}

class _PaginaResultadoPagoState extends State<PaginaResultadoPago> {
  Pedido? pedido;
  ErrorApi? error;
  bool cargando = true;
  int consultas = 0;
  Timer? espera;

  @override
  void initState() {
    super.initState();
    consultar();
  }

  @override
  void dispose() {
    espera?.cancel();
    super.dispose();
  }

  Future<void> consultar({bool reiniciar = false}) async {
    espera?.cancel();
    if (reiniciar) consultas = 0;
    if (pedido == null) {
      setState(() {
        cargando = true;
        error = null;
      });
    }
    try {
      final p = await widget.cliente.obtenerPedido(widget.pedidoId);
      if (!mounted) return;
      setState(() {
        pedido = p;
        error = null;
      });
      consultas++;
      if (resultadoPago(p) == ResultadoPago.esperando &&
          consultas < consultasMaximas) {
        espera = Timer(esperaConsulta, consultar);
      }
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    if (p == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo('Resultado del pago', tamano: tamanoTitulo(context)),
          const SizedBox(height: 28),
          EstadoCarga(
            cargando: cargando,
            error: error,
            reintentar: consultar,
            child: const SizedBox.shrink(),
          ),
        ],
      );
    }
    final resultado = resultadoPago(p);
    final sigue = consultas < consultasMaximas;
    final (icono, titulo, detalle) = switch (resultado) {
      ResultadoPago.aprobado => (
        Lucide.circleCheck,
        'Pago aprobado',
        'Tu pedido ${p.numeroPedido} está pagado. Muestra la credencial de '
            'retiro en ${p.nombreComercial}.',
      ),
      ResultadoPago.rechazado => (
        Lucide.circleX,
        'El pago fue rechazado',
        'No se hizo ningún cobro. Puedes intentarlo de nuevo mientras tus '
            'bolsas sigan retenidas.',
      ),
      ResultadoPago.vencido => (
        Lucide.hourglass,
        'Se acabó el tiempo para pagar',
        'Las bolsas volvieron a la venta y no se hizo ningún cobro.',
      ),
      ResultadoPago.reembolsado => (
        Lucide.triangleAlert,
        'Tu pago llegó tarde',
        'Las bolsas ya no estaban disponibles. Te devolveremos el 100 % al '
            'medio de pago original.',
      ),
      ResultadoPago.esperando => (
        Lucide.hourglass,
        'Esperando la confirmación del pago',
        sigue
            ? 'La pasarela está confirmando tu pago. Esto toma unos segundos.'
            : 'La pasarela aún no confirma tu pago. Actualiza en un momento.',
      ),
      ResultadoPago.otro => (
        Lucide.shoppingBag,
        'Revisa tu pedido',
        'Encontrarás el estado de tu pedido en Mis rescates.',
      ),
    };
    return Semantics(
      liveRegion: true,
      child: MensajePagina(
        titulo: titulo,
        detalle: detalle,
        icono: icono,
        children: [
          if (error != null) MensajeError(error!.mensaje),
          ...switch (resultado) {
            ResultadoPago.aprobado => [
              Boton(
                'Ver credencial de retiro',
                icono: Lucide.ticket,
                alPulsar: () => context.go(rutaCredencial(p.pedidoId)),
              ),
              Boton(
                'Ir a Mis rescates',
                variante: Variante.claro,
                alPulsar: () => context.go(rutaRescates),
              ),
            ],
            ResultadoPago.rechazado => [
              Boton(
                'Intentar de nuevo',
                alPulsar: () => context.go(rutaPago(p.pedidoId)),
              ),
              Boton(
                'Volver al carrito',
                variante: Variante.claro,
                alPulsar: () => context.go(rutaCarrito),
              ),
            ],
            ResultadoPago.vencido => [
              Boton(
                'Descubrir bolsas',
                alPulsar: () => context.go('/vecino/descubrir'),
              ),
            ],
            ResultadoPago.esperando => [
              if (!sigue)
                Boton(
                  'Actualizar',
                  icono: Lucide.refreshCw,
                  alPulsar: () => consultar(reiniciar: true),
                ),
              Boton(
                'Ir a Mis rescates',
                variante: Variante.claro,
                alPulsar: () => context.go(rutaRescates),
              ),
            ],
            _ => [
              Boton(
                'Ir a Mis rescates',
                alPulsar: () => context.go(rutaRescates),
              ),
            ],
          },
        ],
      ),
    );
  }
}
