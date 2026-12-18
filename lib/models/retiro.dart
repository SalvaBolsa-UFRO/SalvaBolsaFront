/// Validación de retiro en el local (#verificarCredencialRetiro y
/// #confirmarEntrega). Solo los datos del contrato que usa la web.
library;

import 'pedido.dart';

class VerificacionRetiro {
  const VerificacionRetiro({
    required this.validacionId,
    required this.expiraEn,
    required this.numeroPedido,
    required this.vecinoNombre,
    required this.items,
    required this.total,
    required this.inicio,
    required this.fin,
    required this.limiteRetiro,
  });
  final String validacionId, numeroPedido, vecinoNombre;

  /// Hasta cuándo se puede confirmar la entrega con esta verificación.
  final DateTime expiraEn;
  final List<ItemPedido> items;
  final int total;
  final DateTime inicio, fin, limiteRetiro;

  factory VerificacionRetiro.fromJson(Map<String, dynamic> j) {
    final pedido = j['pedido'] as Map<String, dynamic>;
    final ventana = pedido['ventana'] as Map<String, dynamic>;
    return VerificacionRetiro(
      validacionId: j['validacionId'] as String,
      expiraEn: DateTime.parse(j['expiraEn'] as String),
      numeroPedido: pedido['numeroPedido'] as String,
      vecinoNombre: pedido['vecinoNombre'] as String,
      items: [for (final i in pedido['items'] as List) ItemPedido.fromJson(i)],
      total: (pedido['total'] as num).toInt(),
      inicio: DateTime.parse(ventana['inicio'] as String),
      fin: DateTime.parse(ventana['fin'] as String),
      limiteRetiro: DateTime.parse(ventana['limiteRetiro'] as String),
    );
  }
}

class EntregaConfirmada {
  const EntregaConfirmada({
    required this.numeroPedido,
    required this.retiradoEn,
    required this.montoLiberado,
    required this.saldoDisponible,
  });
  final String numeroPedido;
  final DateTime retiradoEn;
  final int montoLiberado, saldoDisponible;

  factory EntregaConfirmada.fromJson(Map<String, dynamic> j) =>
      EntregaConfirmada(
        numeroPedido: j['numeroPedido'] as String,
        retiradoEn: DateTime.parse(j['retiradoEn'] as String),
        montoLiberado: (j['montoLiberado'] as num).toInt(),
        saldoDisponible: (j['saldoDisponible'] as num).toInt(),
      );
}
