import '../../../models/comercio.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../publico/validacion_cuentas.dart'
    show campoDelServidor, errorTelefono, maxDireccion, maxNombre;

/// Reglas de RF-06 para los datos del local, revisadas antes de enviar. El
/// servidor las vuelve a revisar.

const camposLocal = [
  'nombreComercial',
  'direccion',
  'comuna',
  'telefonoContacto',
  'horaCierre',
  'horarioHabitualRetiro.inicio',
  'horarioHabitualRetiro.fin',
];

const errorRestringido =
    'No puedes cambiarlo con pedidos pendientes de retiro o con un retiro '
    'de fondos en curso.';

int _minutos(String hhmm) =>
    int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3));
String _hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:'
    '${(m % 60).toString().padLeft(2, '0')}';

/// Horas de 15 en 15 minutos después de [despues] y hasta [hasta]
/// (incluida). [actual] se agrega si cabe, aunque no calce con los cuartos
/// de hora, para no perder lo guardado.
List<String> cuartosDeHora({String? despues, String? hasta, String? actual}) {
  final desde = despues == null ? -1 : _minutos(despues);
  final tope = hasta == null ? 23 * 60 + 59 : _minutos(hasta);
  final todas = <int>{
    for (var m = 0; m < 24 * 60; m += 15)
      if (m > desde && m <= tope) m,
    if (actual != null && _minutos(actual) > desde && _minutos(actual) <= tope)
      _minutos(actual),
  };
  return [for (final m in todas.toList()..sort()) _hhmm(m)];
}

/// "+56912345678" → "912345678", como se escribe en el campo.
String telefonoDeCampo(String numero) => numero.replaceFirst('+56', '');

typedef RevisionLocal = ({
  Map<String, String> errores,
  Map<String, Object?> cambios,
});

/// Errores por campo y, si no hay, solo los datos que cambiaron.
RevisionLocal revisarLocal(
  PerfilLocal antes, {
  required String nombre,
  required String direccion,
  required String comuna,
  required String telefono,
  required String? cierre,
  required String? inicio,
  required String? fin,
}) {
  final celular = leerTelefono(telefono);
  final errores = <String, String>{
    'nombreComercial': ?revisarTexto(
      nombre,
      maxNombre,
      'Escribe el nombre del comercio.',
    ),
    'direccion': ?revisarTexto(
      direccion,
      maxDireccion,
      'Escribe la dirección de retiro.',
    ),
    if (celular == null) 'telefonoContacto': errorTelefono,
    if (cierre == null) 'horaCierre': 'Elige la hora de cierre.',
    if (inicio == null)
      'horarioHabitualRetiro.inicio': 'Elige desde qué hora se retira.',
    if (fin == null)
      'horarioHabitualRetiro.fin': 'Elige hasta qué hora se retira.'
    else if (inicio != null && fin.compareTo(inicio) <= 0)
      'horarioHabitualRetiro.fin': 'Debe terminar después de empezar.'
    else if (cierre != null && fin.compareTo(cierre) > 0)
      'horarioHabitualRetiro.fin':
          'Debe terminar a más tardar a la hora de cierre ($cierre).',
  };
  if (errores.isNotEmpty) return (errores: errores, cambios: const {});
  return (
    errores: const {},
    cambios: {
      if (nombre.trim() != antes.nombreComercial)
        'nombreComercial': nombre.trim(),
      if (direccion.trim() != antes.direccion) 'direccion': direccion.trim(),
      if (comuna != antes.comuna) 'comuna': comuna,
      if (celular != antes.telefonoContacto) 'telefonoContacto': celular,
      if (cierre != antes.horaCierre) 'horaCierre': cierre,
      if (inicio != antes.inicioRetiro || fin != antes.finRetiro)
        'horarioHabitualRetiro': {'inicio': inicio, 'fin': fin},
    },
  );
}

/// Errores del servidor junto a su campo (IU-08). Vacío si el error es de
/// toda la página.
Map<String, String> erroresLocalServidor(ErrorApi e) {
  if (e.codigo == 'CAMBIO_RESTRINGIDO') {
    return {
      for (final c in e.campos)
        if (camposLocal.contains(c)) c: errorRestringido,
    };
  }
  final campo = campoDelServidor(
    e,
    camposLocal,
    textos400: const {
      'nombreComercial': 'Revisa el nombre del comercio.',
      'direccion': 'Revisa la dirección.',
      'telefonoContacto': errorTelefono,
    },
  );
  return campo == null ? const {} : {campo.$1: campo.$2};
}
