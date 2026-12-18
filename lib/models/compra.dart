/// Carrito, pago y credencial de retiro del vecino (RF-20 a RF-22). Solo
/// los datos del contrato que usa la web.
library;

import 'pedido.dart';

/// Bolsas retenidas a la espera del pago (#obtenerCarrito). Un pedido por
/// comercio.
class Carrito {
  const Carrito({
    required this.pedidos,
    required this.bolsasRetenidas,
    required this.maxBolsasRetenidas,
    required this.total,
    required this.horaServidor,
  });
  final List<Pedido> pedidos;
  final int bolsasRetenidas, maxBolsasRetenidas;

  /// Pesos chilenos, sin decimales.
  final int total;

  /// La retención se mide con la hora del servidor (RF-20).
  final DateTime horaServidor;

  factory Carrito.fromJson(Map<String, dynamic> j) => Carrito(
    pedidos: [for (final p in j['pedidos'] as List) Pedido.fromJson(p)],
    bolsasRetenidas: (j['bolsasRetenidas'] as num).toInt(),
    maxBolsasRetenidas: (j['maxBolsasRetenidas'] as num).toInt(),
    total: (j['total'] as num).toInt(),
    horaServidor: DateTime.parse(j['horaServidor'] as String),
  );
}

/// Sesión creada en la pasarela (#iniciarPago): la web lleva al vecino a
/// [urlPago].
class SesionPago {
  const SesionPago(this.urlPago, this.monto);
  final String urlPago;
  final int monto;

  factory SesionPago.fromJson(Map<String, dynamic> j) =>
      SesionPago(j['urlPago'] as String, (j['monto'] as num).toInt());
}

/// Credencial de retiro (#obtenerCredencialRetiro): QR firmado y código de
/// respaldo, con vigencia de 3 horas.
class Credencial {
  const Credencial({
    required this.numeroPedido,
    required this.qrToken,
    required this.codigoRespaldo,
    required this.expiraEn,
    required this.nombreComercial,
    required this.direccion,
    required this.comuna,
    required this.inicio,
    required this.fin,
    required this.limiteRetiro,
    required this.items,
    required this.venceAntesDelLimiteRetiro,
  });
  final String numeroPedido, qrToken, codigoRespaldo;
  final String nombreComercial, direccion, comuna;
  final DateTime expiraEn, inicio, fin, limiteRetiro;
  final List<ItemPedido> items;
  final bool venceAntesDelLimiteRetiro;

  factory Credencial.fromJson(Map<String, dynamic> j) {
    final comercio = j['comercio'] as Map<String, dynamic>;
    final ventana = j['ventana'] as Map<String, dynamic>;
    DateTime fecha(Object? v) => DateTime.parse(v as String);
    return Credencial(
      numeroPedido: j['numeroPedido'] as String,
      qrToken: j['qrToken'] as String,
      codigoRespaldo: j['codigoRespaldo'] as String,
      expiraEn: fecha(j['expiraEn']),
      nombreComercial: comercio['nombreComercial'] as String,
      direccion: comercio['direccion'] as String,
      comuna: comercio['comuna'] as String,
      inicio: fecha(ventana['inicio']),
      fin: fecha(ventana['fin']),
      limiteRetiro: fecha(ventana['limiteRetiro']),
      items: [for (final i in j['items'] as List) ItemPedido.fromJson(i)],
      venceAntesDelLimiteRetiro: j['venceAntesDelLimiteRetiro'] as bool,
    );
  }

  /// Mismas claves del contrato que lee [Credencial.fromJson].
  Map<String, dynamic> toJson() => {
    'numeroPedido': numeroPedido,
    'qrToken': qrToken,
    'codigoRespaldo': codigoRespaldo,
    'expiraEn': expiraEn.toIso8601String(),
    'comercio': {
      'nombreComercial': nombreComercial,
      'direccion': direccion,
      'comuna': comuna,
    },
    'ventana': {
      'inicio': inicio.toIso8601String(),
      'fin': fin.toIso8601String(),
      'limiteRetiro': limiteRetiro.toIso8601String(),
    },
    'items': [for (final i in items) i.toJson()],
    'venceAntesDelLimiteRetiro': venceAntesDelLimiteRetiro,
  };
}

/// "Tienes 1 bolsa reservada (máximo 3 a la vez)." El máximo es por vecino
/// (RNF-29), no el stock de la oferta.
String textoRetenidas(int retenidas, int maximo) =>
    'Tienes $retenidas ${retenidas == 1 ? 'bolsa reservada' : 'bolsas reservadas'}'
    ' (máximo $maximo a la vez).';
