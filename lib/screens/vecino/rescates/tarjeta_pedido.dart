import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/pedido.dart';
import '../../../models/plantilla.dart';
import '../../../models/vecino.dart';
import '../../../services/formato.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../../comercio/productos/piezas_producto.dart';
import '../compra/reglas_compra.dart';
import 'reglas_rescates.dart';

/// Un pedido de Mis rescates: comercio, bolsas, retiro, reembolsos y total.
class TarjetaPedido extends StatelessWidget {
  const TarjetaPedido(this.pedido, {super.key});
  final Pedido pedido;
  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.6);
    final encabezado = Wrap(
      spacing: 24,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Titulo(p.nombreComercial, tamano: 22, nivel: 2),
              Text(
                'Pedido ${p.numeroPedido} · ${diaMes(p.creadoEn)}',
                style: suave,
              ),
            ],
          ),
        ),
        _Insignia(p.estado, p.insignia),
      ],
    );
    final bolsas = Semantics(
      container: true,
      label: 'Bolsas',
      explicitChildNodes: true,
      child: Column(
        children: [
          for (final (i, item) in p.items.indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            MergeSemantics(
              child: Row(
                children: [
                  IconoCategoria(item.categoria),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.nombre, style: letra(alto: 1.6)),
                        Text(
                          categorias[item.categoria] ?? item.categoria,
                          style: suave,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(pesos(item.precioRemate), style: letra(alto: 1.6)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    Widget dato(IconData icono, String nombre, List<(String, bool)> valores) =>
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, size: 18, color: textoSuave),
                  const SizedBox(width: 8),
                  Flexible(child: Text(nombre, style: suave)),
                ],
              ),
              for (final (valor, gris) in valores)
                Padding(
                  padding: const EdgeInsets.only(left: 26, top: 2),
                  child: Text(valor, style: gris ? suave : letra(alto: 1.6)),
                ),
            ],
          ),
        );
    final retiro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dato(Lucide.mapPin, 'Dónde', [
          ('${p.direccion}, ${comunas[p.comuna] ?? p.comuna}', false),
        ]),
        const SizedBox(height: 16),
        dato(Lucide.clock, 'Horario de retiro', [
          (ventanaRetiro(p.inicio, p.fin), false),
          ('Retiro hasta las ${hora(p.limiteRetiro)}', true),
        ]),
      ],
    );
    final detalle = LayoutBuilder(
      builder: (_, medidas) {
        // Dos columnas si caben de a 320 px, como el grid de la web anterior.
        if (medidas.maxWidth < 320 * 2 + 40) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [bolsas, const SizedBox(height: 24), retiro],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: bolsas),
            const SizedBox(width: 40),
            Expanded(child: retiro),
          ],
        );
      },
    );
    final reembolsos = Semantics(
      container: true,
      label: 'Reembolsos',
      explicitChildNodes: true,
      child: Column(
        children: [
          for (final (i, r) in p.reembolsos.indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            MergeSemantics(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: arena,
                  borderRadius: BorderRadius.circular(radio),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    Text(
                      '${tituloReembolso(r.motivo)}: ${pesos(r.monto)}',
                      style: letra(peso: 700, alto: 1.6),
                    ),
                    Text(
                      '${estadoReembolso(r.estado, r.completadoEn)}, '
                      'al medio de pago original.',
                      style: letra(alto: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final pie = Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 20),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: borde)),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(textoTotal(p.estado), style: suave),
                Text(
                  pesos(p.total),
                  style: letra(tamano: 22, peso: 700, alto: 1.4),
                ),
              ],
            ),
          ),
          if (p.retencionExpiraEn != null)
            CuentaRegresiva(hasta: p.retencionExpiraEn!),
          if (p.estado == 'RESERVADA')
            Boton(
              'Ir a pagar',
              etiqueta: 'Ir a pagar el pedido ${p.numeroPedido}',
              iconoFinal: Lucide.arrowRight,
              alPulsar: () => context.go(rutaPago(p.pedidoId)),
            ),
          if (p.credencialDisponible)
            Boton(
              'Ver credencial de retiro',
              etiqueta: 'Ver credencial de retiro del pedido ${p.numeroPedido}',
              icono: Lucide.ticket,
              alPulsar: () => context.go(rutaCredencial(p.pedidoId)),
            ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(angosto ? 20 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: double.infinity, child: encabezado),
          const SizedBox(height: 24),
          detalle,
          if (p.reembolsos.isNotEmpty) ...[
            const SizedBox(height: 24),
            reembolsos,
          ],
          const SizedBox(height: 24),
          pie,
        ],
      ),
    );
  }
}

class _Insignia extends StatelessWidget {
  const _Insignia(this.estado, this.etiqueta);
  final String estado, etiqueta;
  @override
  Widget build(BuildContext context) {
    final (fondo, color) = switch (estado) {
      'RESERVADA' => (naranja, texto),
      'CONFIRMADA' || 'RETIRADA' => (verdeSuave, verdeOscuro),
      _ => (arena, texto),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(etiqueta, style: letra(tamano: 15, peso: 650, color: color)),
    );
  }
}

/// Tiempo que queda para pagar las bolsas del carrito. El lector de
/// pantalla puede leerlo, pero no lo anuncia cada segundo; sí avisa cuando
/// se acaba.
class CuentaRegresiva extends StatefulWidget {
  const CuentaRegresiva({super.key, required this.hasta});
  final DateTime hasta;
  @override
  State<CuentaRegresiva> createState() => _CuentaRegresivaState();
}

class _CuentaRegresivaState extends State<CuentaRegresiva> {
  late final Timer reloj;
  @override
  void initState() {
    super.initState();
    reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_restante() <= Duration.zero) reloj.cancel();
      setState(() {});
    });
  }

  Duration _restante() => widget.hasta.difference(DateTime.now());

  @override
  void dispose() {
    reloj.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final restante = _restante();
    final vigente = restante > Duration.zero;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xfffff3df),
        border: Border.all(color: naranja),
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Lucide.hourglass, size: 20, color: texto),
          const SizedBox(width: 10),
          Flexible(
            child: vigente
                ? Text.rich(
                    TextSpan(
                      text: 'Tiempo para pagar: ',
                      children: [
                        TextSpan(
                          text: tiempoRestante(restante),
                          style: letra(peso: 700).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    style: letra(alto: 1.6),
                  )
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      'Se acabó el tiempo para pagar.',
                      style: letra(alto: 1.6),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
