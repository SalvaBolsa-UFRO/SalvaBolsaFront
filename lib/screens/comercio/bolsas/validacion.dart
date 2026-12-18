import '../../../widgets/formulario.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';

const bolsas = '/comercio/bolsas', bolsaNueva = '$bolsas/nueva';
String rutaBolsa(String id) => '$bolsas/${Uri.encodeComponent(id)}';
String rutaSimilar(String id) => '${rutaBolsa(id)}/similar';

/// Lo que está en pantalla. Las horas son "HH:MM" de hoy en Chile.
class FormularioPublicacion {
  FormularioPublicacion({
    this.plantillaId = '',
    this.cantidad = '',
    this.valorMinimo = '',
    this.precio = '',
    this.inicio = '',
    this.fin = '',
  });

  /// Un producto archivado no se puede usar: queda sin elegir.
  factory FormularioPublicacion.de(
    BorradorSimilar similar,
    Iterable<String> activas,
  ) {
    final b = similar.borrador;
    return FormularioPublicacion(
      plantillaId: activas.contains(b.plantillaId) ? b.plantillaId : '',
      cantidad: '${b.cantidad}',
      valorMinimo: conMiles('${b.valorMinimoGarantizado}'),
      precio: conMiles('${b.precioRemate}'),
      inicio: horaDeCampo(b.ventanaInicio),
      fin: horaDeCampo(b.ventanaFin),
    );
  }

  String plantillaId, cantidad, valorMinimo, precio, inicio, fin;

  /// Cuerpo de #18 y #19. Llamar solo si [validarPublicacion] no encontró
  /// errores.
  Map<String, dynamic> cuerpo(DateTime ahora) => {
    'plantillaId': plantillaId,
    'cantidad': leerPesos(cantidad),
    'valorMinimoGarantizado': leerPesos(valorMinimo),
    'precioRemate': leerPesos(precio),
    'ventanaInicio': instanteDeHoy(leerHora(inicio)!, ahora),
    'ventanaFin': instanteDeHoy(leerHora(fin)!, ahora),
  };
}

/// Campos en el orden de la página.
const camposPublicacion = [
  'plantillaId',
  'cantidad',
  'valorMinimo',
  'precio',
  'inicio',
  'fin',
];

const _formatoHora = 'Elige una hora de la lista.';

/// Mensaje de RF-08 A2.
String antesDelCierre(String? cierre) => cierre == null
    ? 'La ventana debe terminar antes del cierre del local.'
    : 'La ventana debe terminar antes del cierre ($cierre).';

/// Reglas de RF-08 que se revisan en pantalla. [cierre] es la hora de
/// cierre del local, si se conoce; si no, la revisa el servidor.
Map<String, String> validarPublicacion(
  FormularioPublicacion f,
  DateTime ahora, {
  String? cierre,
}) {
  final errores = <String, String>{};
  final cantidad = leerPesos(f.cantidad);
  final valor = leerPesos(f.valorMinimo);
  final precio = leerPesos(f.precio);
  final inicio = leerHora(f.inicio), fin = leerHora(f.fin);

  if (f.plantillaId.isEmpty) {
    errores['plantillaId'] = 'Elige un producto guardado.';
  }
  if (cantidad == null) {
    errores['cantidad'] = 'Escribe una cantidad entera de 1 o más.';
  }
  if (valor == null) {
    errores['valorMinimo'] =
        'Escribe un valor entero mayor que 0. Ejemplo: 9.500.';
  }
  if (precio == null) {
    errores['precio'] = 'Escribe un precio entero mayor que 0. Ejemplo: 2.990.';
  } else if (valor != null && precio * 2 > valor) {
    errores['precio'] = 'El descuento debe ser de al menos 50 %.';
  }

  if (f.inicio.trim().isEmpty) {
    errores['inicio'] = 'Elige la hora de inicio.';
  } else if (inicio == null) {
    errores['inicio'] = _formatoHora;
  }
  if (f.fin.trim().isEmpty) {
    errores['fin'] = 'Elige la hora de fin.';
  } else if (fin == null) {
    errores['fin'] = _formatoHora;
  } else if (inicio != null && fin.compareTo(inicio) <= 0) {
    errores['fin'] = 'El fin debe ser después del inicio.';
  } else if (fin.compareTo(horaDeCampo(ahora)) <= 0) {
    errores['fin'] = 'Este horario ya terminó hoy. Elige uno nuevo.';
  } else if (cierre != null && fin.compareTo(cierre) > 0) {
    errores['fin'] = antesDelCierre(cierre);
  }
  return errores;
}

/// Descuento y total. Null si los números aún no sirven.
({int descuento, int total})? resumenPublicacion(FormularioPublicacion f) {
  final cantidad = leerPesos(f.cantidad);
  final valor = leerPesos(f.valorMinimo);
  final precio = leerPesos(f.precio);
  if (cantidad == null || valor == null || precio == null || precio >= valor) {
    return null;
  }
  // Hacia abajo: 49,9 % no debe verse como 50 %.
  return (descuento: (valor - precio) * 100 ~/ valor, total: cantidad * precio);
}

int _minutos(String hhmm) =>
    int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3));
String _hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:'
    '${(m % 60).toString().padLeft(2, '0')}';

/// Límite de retiro de RF-08: el menor entre el fin más 15 minutos y el
/// cierre.
String limiteRetiro(String fin, String cierre) {
  final m = _minutos(fin) + 15;
  return m < _minutos(cierre) ? _hhmm(m) : cierre;
}

// Las horas se eligen de 15 en 15 minutos, en horario laboral: de 07:00
// a 21:00.
const _paso = 15, _primera = 7 * 60, _ultima = 21 * 60;
int _menor(int a, int b) => a < b ? a : b;
int _mayor(int a, int b) => a > b ? a : b;

List<String> _ordenar(Iterable<int> minutos, String? actual) {
  final todas = {...minutos, ?(actual == null ? null : _minutos(actual))};
  return [for (final m in todas.toList()..sort()) _hhmm(m)];
}

/// Horas de inicio: desde el cuarto de hora en curso hasta antes del
/// cierre. [actual] se agrega aunque no calce, para no perder lo copiado.
List<String> horasInicio(DateTime ahora, {String? cierre, String? actual}) {
  final desde = _mayor(_minutos(horaDeCampo(ahora)) ~/ _paso * _paso, _primera);
  final hasta = _menor(
    cierre == null ? _ultima : _minutos(cierre) - 1,
    _ultima - _paso,
  );
  return _ordenar([for (var m = desde; m <= hasta; m += _paso) m], actual);
}

/// Horas de fin: después de ahora y del inicio, y hasta el cierre.
List<String> horasFin(
  DateTime ahora, {
  String? cierre,
  String? inicio,
  String? actual,
}) {
  final despues = [
    _minutos(horaDeCampo(ahora)),
    if (inicio != null) _minutos(inicio),
  ].reduce((a, b) => a > b ? a : b);
  final hasta = _menor(cierre == null ? _ultima : _minutos(cierre), _ultima);
  return _ordenar([
    for (var m = (despues ~/ _paso + 1) * _paso; m <= hasta; m += _paso) m,
    // El cierre puede no calzar con los cuartos de hora.
    if (hasta > despues) hasta,
  ], actual);
}

/// Errores del servidor junto al campo que corresponde (IU-08). Null si no
/// son de un campo.
Map<String, String>? erroresDelServidor(ErrorApi e, {String? cierre}) =>
    switch (e.codigo) {
      'DESCUENTO_INSUFICIENTE' => {
        'precio': 'El descuento debe ser de al menos 50 %.',
      },
      'VENTANA_INVALIDA' => {'fin': 'Ingresa un horario válido para hoy.'},
      'VENTANA_POSTERIOR_AL_CIERRE' => {'fin': antesDelCierre(cierre)},
      'TRANSICION_NO_PERMITIDA' => {
        'plantillaId': 'Este producto está archivado. Elige otro.',
      },
      'RECURSO_NO_ENCONTRADO' || 'RECURSO_AJENO' => {
        'plantillaId': 'Este producto ya no está disponible. Elige otro.',
      },
      _ => null,
    };
