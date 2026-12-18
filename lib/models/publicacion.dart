/// Publicaciones de bolsas del comercio (#18–23; RF-08 a RF-11).
library;

/// Datos del paso 1 para publicar bolsas (PublicacionBorrador en el
/// contrato).
class DatosPublicacion {
  const DatosPublicacion({
    required this.plantillaId,
    required this.cantidad,
    required this.valorMinimoGarantizado,
    required this.precioRemate,
    required this.ventanaInicio,
    required this.ventanaFin,
  });
  final String plantillaId;
  final int cantidad;

  /// Pesos chilenos, sin decimales.
  final int valorMinimoGarantizado, precioRemate;
  final DateTime ventanaInicio, ventanaFin;

  factory DatosPublicacion.fromJson(Map<String, dynamic> j) => DatosPublicacion(
    plantillaId: j['plantillaId'] as String,
    cantidad: (j['cantidad'] as num).toInt(),
    valorMinimoGarantizado: (j['valorMinimoGarantizado'] as num).toInt(),
    precioRemate: (j['precioRemate'] as num).toInt(),
    ventanaInicio: DateTime.parse(j['ventanaInicio'] as String),
    ventanaFin: DateTime.parse(j['ventanaFin'] as String),
  );
}

/// Datos copiados de una publicación anterior, para hoy. No publica nada.
class BorradorSimilar {
  const BorradorSimilar({
    required this.publicacionOrigenId,
    required this.borrador,
    required this.horarioValido,
  });
  final String publicacionOrigenId;
  final DatosPublicacion borrador;

  /// false si el horario copiado ya terminó hoy.
  final bool horarioValido;

  factory BorradorSimilar.fromJson(Map<String, dynamic> j) => BorradorSimilar(
    publicacionOrigenId: j['publicacionOrigenId'] as String,
    borrador: DatosPublicacion.fromJson(j['borrador'] as Map<String, dynamic>),
    horarioValido: j['horarioValido'] as bool,
  );
}

/// Cuerpo de #18 y #19. Las horas van con la zona de Chile.
Map<String, dynamic> datosAJson(
  DatosPublicacion d, {
  required String inicio,
  required String fin,
}) => {
  'plantillaId': d.plantillaId,
  'cantidad': d.cantidad,
  'valorMinimoGarantizado': d.valorMinimoGarantizado,
  'precioRemate': d.precioRemate,
  'ventanaInicio': inicio,
  'ventanaFin': fin,
};

/// Ventana de retiro con su límite y el cierre del local (RD-01).
class VentanaRetiro {
  const VentanaRetiro({
    required this.inicio,
    required this.fin,
    required this.limiteRetiro,
    required this.corteCierre,
  });
  final DateTime inicio, fin, limiteRetiro, corteCierre;

  factory VentanaRetiro.fromJson(Map<String, dynamic> j) {
    DateTime fecha(String campo) => DateTime.parse(j[campo] as String);
    return VentanaRetiro(
      inicio: fecha('inicio'),
      fin: fecha('fin'),
      limiteRetiro: fecha('limiteRetiro'),
      corteCierre: fecha('corteCierre'),
    );
  }
}

/// Producto de la publicación (PlantillaResumen).
class ProductoPublicado {
  const ProductoPublicado(this.plantillaId, this.nombre, this.categoria);
  final String plantillaId, nombre, categoria;
  factory ProductoPublicado.fromJson(Map<String, dynamic> j) =>
      ProductoPublicado(
        j['plantillaId'] as String,
        j['nombre'] as String,
        j['categoria'] as String,
      );
}

/// Resumen del paso 2, calculado por el servidor (#18). No publica nada.
class Previsualizacion {
  const Previsualizacion({
    required this.producto,
    required this.cantidad,
    required this.valorMinimo,
    required this.precio,
    required this.descuento,
    required this.ahorroMinimo,
    required this.ventana,
    required this.total,
    required this.comision,
  });
  final ProductoPublicado producto;
  final int cantidad, valorMinimo, precio, descuento, ahorroMinimo;
  final VentanaRetiro ventana;
  final int total, comision;

  factory Previsualizacion.fromJson(Map<String, dynamic> j) {
    final b = j['borrador'] as Map<String, dynamic>;
    int n(Map<String, dynamic> m, String c) => (m[c] as num).toInt();
    return Previsualizacion(
      producto: ProductoPublicado.fromJson(j['plantilla']),
      cantidad: n(b, 'cantidad'),
      valorMinimo: n(b, 'valorMinimoGarantizado'),
      precio: n(b, 'precioRemate'),
      descuento: n(j, 'descuentoPorcentaje'),
      ahorroMinimo: n(j, 'ahorroMinimo'),
      ventana: VentanaRetiro.fromJson(j['ventana']),
      total: n(j, 'totalPotencial'),
      comision: n(j, 'comisionPorcentaje'),
    );
  }
}

/// Bolsas de una publicación según su estado.
class ConteoBolsas {
  const ConteoBolsas({
    required this.total,
    required this.disponible,
    required this.reservada,
    required this.retirada,
    required this.expirada,
    required this.despublicada,
  });
  final int total, disponible, reservada, retirada, expirada, despublicada;
  factory ConteoBolsas.fromJson(Map<String, dynamic> j) {
    int n(String c) => (j[c] as num).toInt();
    return ConteoBolsas(
      total: n('total'),
      disponible: n('disponible'),
      reservada: n('reservada'),
      retirada: n('retirada'),
      expirada: n('expirada'),
      despublicada: n('despublicada'),
    );
  }
}

/// Pedido pagado que espera su retiro (PedidoResumenComercio).
class PedidoConfirmado {
  const PedidoConfirmado({
    required this.pedidoId,
    required this.numeroPedido,
    required this.vecinoNombre,
    required this.cantidadBolsas,
    required this.total,
  });
  final String pedidoId, numeroPedido, vecinoNombre;
  final int cantidadBolsas, total;
  factory PedidoConfirmado.fromJson(Map<String, dynamic> j) => PedidoConfirmado(
    pedidoId: j['pedidoId'] as String,
    numeroPedido: j['numeroPedido'] as String,
    vecinoNombre: j['vecinoNombre'] as String,
    cantidadBolsas: (j['cantidadBolsas'] as num).toInt(),
    total: (j['total'] as num).toInt(),
  );
}

/// Publicación propia (#19, #20 y #21).
class PublicacionComercio {
  const PublicacionComercio({
    required this.publicacionId,
    required this.producto,
    required this.precio,
    required this.valorMinimo,
    required this.descuento,
    required this.ventana,
    required this.conteo,
    required this.ventaAbierta,
    required this.total,
    required this.pedidos,
    required this.creadaEn,
  });
  final String publicacionId;
  final ProductoPublicado producto;
  final int precio, valorMinimo, descuento, total;
  final VentanaRetiro ventana;
  final ConteoBolsas conteo;
  final bool ventaAbierta;
  final List<PedidoConfirmado> pedidos;
  final DateTime creadaEn;

  factory PublicacionComercio.fromJson(Map<String, dynamic> j) =>
      PublicacionComercio(
        publicacionId: j['publicacionId'] as String,
        producto: ProductoPublicado.fromJson(j['plantilla']),
        precio: (j['precioRemate'] as num).toInt(),
        valorMinimo: (j['valorMinimoGarantizado'] as num).toInt(),
        descuento: (j['descuentoPorcentaje'] as num).toInt(),
        ventana: VentanaRetiro.fromJson(j['ventana']),
        conteo: ConteoBolsas.fromJson(j['conteo']),
        ventaAbierta: j['ventaAbierta'] as bool,
        total: (j['totalPotencial'] as num).toInt(),
        pedidos: [
          for (final p in (j['pedidosConfirmados'] as List?) ?? const [])
            PedidoConfirmado.fromJson(p),
        ],
        creadaEn: DateTime.parse(j['creadaEn'] as String),
      );
}

/// Una página de publicaciones (#20).
class PaginaPublicaciones {
  const PaginaPublicaciones(this.items, this.totalItems, this.totalPaginas);
  final List<PublicacionComercio> items;
  final int totalItems, totalPaginas;
  factory PaginaPublicaciones.fromJson(Map<String, dynamic> j) {
    final meta = j['meta'] as Map<String, dynamic>;
    return PaginaPublicaciones(
      [for (final p in j['items'] as List) PublicacionComercio.fromJson(p)],
      (meta['totalItems'] as num).toInt(),
      (meta['totalPages'] as num).toInt(),
    );
  }
}

/// Resultado de #23: cuántas se despublicaron de verdad (RF-11 A1).
class Despublicadas {
  const Despublicadas(this.cantidad, this.conteo);
  final int cantidad;
  final ConteoBolsas conteo;
  factory Despublicadas.fromJson(Map<String, dynamic> j) => Despublicadas(
    (j['cantidadDespublicada'] as num).toInt(),
    ConteoBolsas.fromJson(j['conteo']),
  );
}

/// Hora de cierre y horario habitual del local, "HH:MM" (#10, RF-06).
class HorarioLocal {
  const HorarioLocal({required this.cierre, this.inicio, this.fin});
  final String cierre;
  final String? inicio, fin;
  factory HorarioLocal.fromJson(Map<String, dynamic> j) {
    final habitual = j['horarioHabitualRetiro'] as Map<String, dynamic>?;
    return HorarioLocal(
      cierre: j['horaCierre'] as String,
      inicio: habitual?['inicio'] as String?,
      fin: habitual?['fin'] as String?,
    );
  }
}
