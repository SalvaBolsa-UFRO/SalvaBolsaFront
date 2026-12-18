/// Pedidos del vecino para Mis rescates (#41). Solo los datos del contrato
/// que usa la web.
library;

/// Estados del historial, con el texto del filtro.
const estadosHistorial = {
  'RETIRADA': 'Retirado',
  'EXPIRADA_NO_SHOW': 'No retirado',
  'ANULADA': 'Anulado',
  'CANCELADA_REEMBOLSADA': 'Cancelado · Reembolsado',
};

enum GrupoPedidos { activos, historial }

class Reembolso {
  const Reembolso({
    required this.reembolsoId,
    required this.motivo,
    required this.monto,
    required this.estado,
    this.completadoEn,
  });

  /// NO_RETIRO_30, PAGO_TARDIO_100 o COBRO_DUPLICADO_100.
  final String reembolsoId, motivo, estado;

  /// Pesos chilenos, sin decimales.
  final int monto;
  final DateTime? completadoEn;

  factory Reembolso.fromJson(Map<String, dynamic> j) => Reembolso(
    reembolsoId: j['reembolsoId'] as String,
    motivo: j['motivo'] as String,
    monto: (j['monto'] as num).toInt(),
    estado: j['estado'] as String,
    completadoEn: _fecha(j['completadoEn']),
  );
}

class ItemPedido {
  const ItemPedido({
    required this.itemId,
    required this.nombre,
    required this.categoria,
    required this.precioRemate,
    this.valorMinimoGarantizado = 0,
    this.publicacionId,
  });
  final String itemId, nombre, categoria;
  final int precioRemate, valorMinimoGarantizado;

  /// Publicación de la bolsa: sirve para consultar sus alérgenos (#26).
  final String? publicacionId;

  factory ItemPedido.fromJson(Map<String, dynamic> j) => ItemPedido(
    itemId: j['itemId'] as String,
    nombre: j['nombre'] as String,
    categoria: j['categoria'] as String,
    precioRemate: (j['precioRemate'] as num).toInt(),
    valorMinimoGarantizado: (j['valorMinimoGarantizado'] as num?)?.toInt() ?? 0,
    publicacionId: j['publicacionId'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'nombre': nombre,
    'categoria': categoria,
    'precioRemate': precioRemate,
    'valorMinimoGarantizado': valorMinimoGarantizado,
    if (publicacionId != null) 'publicacionId': publicacionId,
  };
}

/// Cobro en la pasarela: PENDIENTE, APROBADO, RECHAZADO o VENCIDO.
class InfoPago {
  const InfoPago(this.estado, {this.pagoTardio = false});
  final String estado;
  final bool pagoTardio;

  factory InfoPago.fromJson(Map<String, dynamic> j) => InfoPago(
    j['estado'] as String,
    pagoTardio: j['pagoTardio'] as bool? ?? false,
  );
}

class Pedido {
  const Pedido({
    required this.pedidoId,
    required this.numeroPedido,
    required this.estado,
    required this.insignia,
    required this.nombreComercial,
    required this.direccion,
    required this.comuna,
    required this.items,
    required this.total,
    required this.inicio,
    required this.fin,
    required this.limiteRetiro,
    this.corteCierre,
    this.retencionExpiraEn,
    this.pago,
    required this.credencialDisponible,
    required this.reembolsos,
    required this.creadoEn,
  });
  final String pedidoId, numeroPedido, estado;

  /// Texto del estado, escrito por el backend.
  final String insignia;
  final String nombreComercial, direccion, comuna;
  final List<ItemPedido> items;
  final int total;
  final DateTime inicio, fin, limiteRetiro, creadoEn;

  /// Cierre del local: desde ahí se aplica la regla No retiro 70/30.
  final DateTime? corteCierre;
  final InfoPago? pago;

  /// Solo mientras el pedido está en el carrito.
  final DateTime? retencionExpiraEn;
  final bool credencialDisponible;
  final List<Reembolso> reembolsos;

  factory Pedido.fromJson(Map<String, dynamic> j) {
    final comercio = j['comercio'] as Map<String, dynamic>;
    final ventana = j['ventana'] as Map<String, dynamic>;
    return Pedido(
      pedidoId: j['pedidoId'] as String,
      numeroPedido: j['numeroPedido'] as String,
      estado: j['estado'] as String,
      insignia: j['insignia'] as String,
      nombreComercial: comercio['nombreComercial'] as String,
      direccion: comercio['direccion'] as String,
      comuna: comercio['comuna'] as String,
      items: [for (final i in j['items'] as List) ItemPedido.fromJson(i)],
      total: (j['total'] as num).toInt(),
      inicio: DateTime.parse(ventana['inicio'] as String),
      fin: DateTime.parse(ventana['fin'] as String),
      limiteRetiro: DateTime.parse(ventana['limiteRetiro'] as String),
      corteCierre: _fecha(ventana['corteCierre']),
      retencionExpiraEn: _fecha(j['retencionExpiraEn']),
      pago: j['pago'] == null ? null : InfoPago.fromJson(j['pago']),
      credencialDisponible: j['credencialDisponible'] as bool? ?? false,
      reembolsos: [
        for (final r in j['reembolsos'] as List? ?? const [])
          Reembolso.fromJson(r),
      ],
      creadoEn: DateTime.parse(j['creadoEn'] as String),
    );
  }
}

class PaginaPedidos {
  const PaginaPedidos(this.items, this.totalItems, this.totalPaginas);
  final List<Pedido> items;
  final int totalItems, totalPaginas;

  factory PaginaPedidos.fromJson(Map<String, dynamic> j) {
    final meta = j['meta'] as Map<String, dynamic>;
    return PaginaPedidos(
      [for (final p in j['items'] as List) Pedido.fromJson(p)],
      (meta['totalItems'] as num).toInt(),
      (meta['totalPages'] as num).toInt(),
    );
  }
}

DateTime? _fecha(Object? valor) =>
    valor == null ? null : DateTime.parse(valor as String);
