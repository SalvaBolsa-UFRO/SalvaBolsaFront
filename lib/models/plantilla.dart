/// Producto guardado del comercio (plantilla en el contrato, #13–17).
library;

const categorias = {
  'PANADERIA_PASTELERIA': 'Panadería y pastelería',
  'FRUTAS_VERDURAS': 'Frutas y verduras',
  'LACTEOS': 'Lácteos',
  'FIAMBRERIA': 'Fiambrería',
  'ABARROTES': 'Abarrotes',
};

const alergenos = {
  'GLUTEN': 'Gluten',
  'LECHE_LACTOSA': 'Leche y lactosa',
  'HUEVO': 'Huevo',
  'FRUTOS_SECOS': 'Frutos secos',
  'MANI': 'Maní',
  'SOYA': 'Soya',
  'PESCADO': 'Pescado',
  'CRUSTACEOS_MARISCOS': 'Crustáceos y mariscos',
  'SESAMO': 'Sésamo',
  'SULFITOS': 'Sulfitos',
  sinAlergenos: 'Sin alérgenos declarados',
};
const sinAlergenos = 'SIN_ALERGENOS_DECLARADOS';

/// Datos que escribe el comercio.
class DatosPlantilla {
  const DatosPlantilla({
    required this.nombre,
    required this.categoria,
    required this.descripcionContenido,
    required this.alergenos,
    required this.valorReferencia,
  });
  final String nombre, categoria, descripcionContenido;
  final List<String> alergenos;

  /// Pesos chilenos, sin decimales.
  final int valorReferencia;

  Map<String, Object> toJson() => {
    'nombre': nombre,
    'categoria': categoria,
    'descripcionContenido': descripcionContenido,
    'alergenos': alergenos,
    'valorReferencia': valorReferencia,
  };
}

class Plantilla extends DatosPlantilla {
  const Plantilla({
    required this.plantillaId,
    required super.nombre,
    required super.categoria,
    required super.descripcionContenido,
    required super.alergenos,
    required super.valorReferencia,
    required this.archivada,
    required this.creadaEn,
    required this.actualizadaEn,
  });
  final String plantillaId;
  final bool archivada;
  final DateTime creadaEn, actualizadaEn;

  factory Plantilla.fromJson(Map<String, dynamic> j) => Plantilla(
    plantillaId: j['plantillaId'] as String,
    nombre: j['nombre'] as String,
    categoria: j['categoria'] as String,
    descripcionContenido: j['descripcionContenido'] as String,
    alergenos: [for (final a in j['alergenos'] as List) a as String],
    valorReferencia: (j['valorReferencia'] as num).toInt(),
    archivada: j['archivada'] as bool? ?? false,
    creadaEn: DateTime.parse(j['creadaEn'] as String),
    actualizadaEn: DateTime.parse(j['actualizadaEn'] as String),
  );
}
