/// Bolsas cercanas de Descubrir (#25). Solo los datos del contrato que usa
/// la web.
library;

/// Punto del dispositivo, en grados.
class Posicion {
  const Posicion(this.lat, this.lng);
  final double lat, lng;
  @override
  bool operator ==(Object other) =>
      other is Posicion && other.lat == lat && other.lng == lng;
  @override
  int get hashCode => Object.hash(lat, lng);
}

/// Horario de retiro. Las fechas llegan con zona y se guardan en UTC.
class Ventana {
  const Ventana(this.inicio, this.fin, this.limiteRetiro);
  final DateTime inicio, fin, limiteRetiro;
}

/// Tarjeta de Descubrir: una por publicación.
class BolsaCercana {
  const BolsaCercana({
    required this.publicacionId,
    required this.nombre,
    required this.categoria,
    required this.nombreComercial,
    required this.direccion,
    required this.comuna,
    required this.distanciaMetros,
    required this.ventana,
    required this.bolsasDisponibles,
    required this.precioRemate,
    required this.valorMinimoGarantizado,
    required this.descuentoPorcentaje,
  });
  final String publicacionId, nombre, categoria;
  final String nombreComercial, direccion, comuna;
  final int distanciaMetros, bolsasDisponibles, descuentoPorcentaje;

  /// Pesos chilenos, sin decimales.
  final int precioRemate, valorMinimoGarantizado;
  final Ventana ventana;

  factory BolsaCercana.fromJson(Map<String, dynamic> j) {
    final comercio = j['comercio'] as Map<String, dynamic>;
    final v = j['ventana'] as Map<String, dynamic>;
    DateTime fecha(String campo) => DateTime.parse(v[campo] as String);
    return BolsaCercana(
      publicacionId: j['publicacionId'] as String,
      nombre: j['nombre'] as String,
      categoria: j['categoria'] as String,
      nombreComercial: comercio['nombreComercial'] as String,
      direccion: comercio['direccion'] as String,
      comuna: comercio['comuna'] as String,
      distanciaMetros: (j['distanciaMetros'] as num).round(),
      ventana: Ventana(fecha('inicio'), fecha('fin'), fecha('limiteRetiro')),
      bolsasDisponibles: (j['bolsasDisponibles'] as num).toInt(),
      precioRemate: (j['precioRemate'] as num).toInt(),
      valorMinimoGarantizado: (j['valorMinimoGarantizado'] as num).toInt(),
      descuentoPorcentaje: (j['descuentoPorcentaje'] as num).toInt(),
    );
  }
}

class PaginaCercanas {
  const PaginaCercanas({
    required this.items,
    required this.totalItems,
    required this.totalPaginas,
    required this.origen,
    this.horaServidor,
  });
  final List<BolsaCercana> items;
  final int totalItems, totalPaginas;

  /// Desde dónde se midieron las distancias: GPS_DISPOSITIVO,
  /// COMUNA_PERFIL o COMUNA_PARAMETRO.
  final String origen;
  final DateTime? horaServidor;

  factory PaginaCercanas.fromJson(Map<String, dynamic> j) {
    final meta = j['meta'] as Map<String, dynamic>;
    final hora = j['horaServidor'] as String?;
    return PaginaCercanas(
      items: [
        for (final b in j['items'] as List)
          BolsaCercana.fromJson(b as Map<String, dynamic>),
      ],
      totalItems: (meta['totalItems'] as num).toInt(),
      totalPaginas: (meta['totalPages'] as num).toInt(),
      origen: j['origenUbicacion'] as String,
      horaServidor: hora == null ? null : DateTime.parse(hora),
    );
  }
}
