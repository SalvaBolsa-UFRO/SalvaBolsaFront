/// Detalle público de una bolsa (#26, RF-19): lo que se necesita para
/// decidir la compra.
library;

import 'bolsa_cercana.dart';

/// Textos obligatorios previos a la compra (IU-06). Los escribe el backend.
class AvisosPreCompra {
  const AvisosPreCompra({
    required this.contenidoSorpresa,
    required this.reglaNoRetiro,
    required this.sinCancelacion,
  });
  final String contenidoSorpresa, reglaNoRetiro, sinCancelacion;
}

class DetalleBolsa {
  const DetalleBolsa({
    required this.publicacionId,
    required this.nombre,
    required this.categoria,
    required this.nombreComercial,
    required this.direccion,
    required this.comuna,
    required this.ventana,
    required this.bolsasDisponibles,
    required this.precioRemate,
    required this.valorMinimoGarantizado,
    required this.descuentoPorcentaje,
    required this.descripcionContenido,
    required this.alergenos,
    required this.ahorroMinimo,
    required this.agregable,
    required this.avisos,
    this.distanciaMetros,
    this.corteCierre,
  });
  final String publicacionId, nombre, categoria;
  final String nombreComercial, direccion, comuna, descripcionContenido;

  /// Sin ubicación (ni coordenadas, ni perfil, ni comuna) no viene.
  final int? distanciaMetros;
  final int bolsasDisponibles, descuentoPorcentaje;

  /// Pesos chilenos, sin decimales.
  final int precioRemate, valorMinimoGarantizado, ahorroMinimo;
  final Ventana ventana;
  final DateTime? corteCierre;
  final List<String> alergenos;

  /// Falso si se agotó o la venta cerró (RF-19 A1).
  final bool agregable;
  final AvisosPreCompra avisos;

  bool get agotada => bolsasDisponibles == 0;

  /// La misma bolsa, ya sin unidades: se agotó mientras se miraba.
  DetalleBolsa sinStock() => DetalleBolsa(
    publicacionId: publicacionId,
    nombre: nombre,
    categoria: categoria,
    nombreComercial: nombreComercial,
    direccion: direccion,
    comuna: comuna,
    ventana: ventana,
    bolsasDisponibles: 0,
    precioRemate: precioRemate,
    valorMinimoGarantizado: valorMinimoGarantizado,
    descuentoPorcentaje: descuentoPorcentaje,
    descripcionContenido: descripcionContenido,
    alergenos: alergenos,
    ahorroMinimo: ahorroMinimo,
    agregable: false,
    avisos: avisos,
    distanciaMetros: distanciaMetros,
    corteCierre: corteCierre,
  );

  factory DetalleBolsa.fromJson(Map<String, dynamic> j) {
    final comercio = j['comercio'] as Map<String, dynamic>;
    final v = j['ventana'] as Map<String, dynamic>;
    final a = j['avisos'] as Map<String, dynamic>;
    DateTime fecha(String campo) => DateTime.parse(v[campo] as String);
    final corte = v['corteCierre'] as String?;
    return DetalleBolsa(
      publicacionId: j['publicacionId'] as String,
      nombre: j['nombre'] as String,
      categoria: j['categoria'] as String,
      nombreComercial: comercio['nombreComercial'] as String,
      direccion: comercio['direccion'] as String,
      comuna: comercio['comuna'] as String,
      distanciaMetros: (j['distanciaMetros'] as num?)?.round(),
      ventana: Ventana(fecha('inicio'), fecha('fin'), fecha('limiteRetiro')),
      corteCierre: corte == null ? null : DateTime.parse(corte),
      bolsasDisponibles: (j['bolsasDisponibles'] as num).toInt(),
      precioRemate: (j['precioRemate'] as num).toInt(),
      valorMinimoGarantizado: (j['valorMinimoGarantizado'] as num).toInt(),
      descuentoPorcentaje: (j['descuentoPorcentaje'] as num).toInt(),
      descripcionContenido: j['descripcionContenido'] as String,
      alergenos: [for (final x in j['alergenos'] as List) x as String],
      ahorroMinimo: (j['ahorroMinimo'] as num).toInt(),
      agregable: j['agregable'] as bool,
      avisos: AvisosPreCompra(
        contenidoSorpresa: a['contenidoSorpresa'] as String,
        reglaNoRetiro: a['reglaNoRetiro'] as String,
        sinCancelacion: a['sinCancelacion'] as String,
      ),
    );
  }
}
