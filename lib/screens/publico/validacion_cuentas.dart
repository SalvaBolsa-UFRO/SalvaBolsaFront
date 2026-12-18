import '../../services/cliente.dart';
import '../../services/formato.dart';

/// Reglas de RF-01, RF-02 y RF-04, revisadas antes de enviar. El servidor
/// las vuelve a revisar; sus errores se ubican con [campoDelServidor].

const maxNombre = 80, maxBarrio = 80, maxDireccion = 160;

final _correo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? revisarCorreo(String email) => email.trim().isEmpty
    ? 'Escribe tu correo.'
    : !_correo.hasMatch(email.trim())
    ? 'Escribe un correo válido, por ejemplo nombre@correo.cl.'
    : null;

const reglaPassword = 'Al menos 8 caracteres, con letras y números.';

/// Cada regla de la contraseña de RF-01 y si [clave] la cumple.
List<(String, bool)> reglasPassword(String clave) {
  final n = clave.runes.length;
  return [
    ('Entre 8 y 72 caracteres', n >= 8 && n <= 72),
    ('Al menos una letra', RegExp('[A-Za-z]').hasMatch(clave)),
    ('Al menos un número', RegExp('[0-9]').hasMatch(clave)),
  ];
}

/// Contraseña de RF-01: de 8 a 72 caracteres, con letras y números.
String? revisarPassword(String clave) {
  if (clave.isEmpty) return 'Escribe una contraseña.';
  final n = clave.runes.length;
  if (n < 8) return 'Usa al menos 8 caracteres.';
  if (n > 72) return 'Usa 72 caracteres como máximo.';
  if (!RegExp('[A-Za-z]').hasMatch(clave) || !RegExp('[0-9]').hasMatch(clave)) {
    return 'Usa letras y números.';
  }
  return null;
}

const errorTelefono = 'Escribe un celular chileno. Ejemplo: 9 1234 5678.';

/// "76.543.210-3" o "765432103" → "76543210-3". Null si no tiene la forma
/// de un RUT.
String? leerRut(String texto) {
  final limpio = texto.replaceAll(RegExp(r'[\s.]'), '').toUpperCase();
  final m = RegExp(r'^(\d{7,8})-?([\dK])$').firstMatch(limpio);
  return m == null ? null : '${m[1]}-${m[2]}';
}

/// RUT comercial: descarta números de relleno aunque pasen el módulo 11.
bool rutValido(String rut) {
  final normalizado = leerRut(rut);
  if (normalizado == null) return false;
  final partes = normalizado.split('-');
  final numero = partes.first.replaceFirst(RegExp(r'^0+'), '');
  if (numero.length < 7 || numero.split('').toSet().length == 1) return false;
  var suma = 0, factor = 2;
  for (final d in partes[0].split('').reversed) {
    suma += int.parse(d) * factor;
    factor = factor == 7 ? 2 : factor + 1;
  }
  final resto = 11 - suma % 11;
  final esperado = resto == 11
      ? '0'
      : resto == 10
      ? 'K'
      : '$resto';
  return partes[1] == esperado;
}

typedef Resultado = ({
  Map<String, String> errores,
  Map<String, Object?>? cuerpo,
});

/// Datos del vecino (RF-01) listos para enviar, o los errores por campo.
Resultado validarVecino({
  required String nombre,
  required String email,
  required String telefono,
  required String password,
  required String? comuna,
  required String barrio,
  required bool acepta,
}) {
  final celular = leerTelefono(telefono);
  final errores = <String, String>{
    'nombre': ?_revisarNombre(nombre, 'Escribe tu nombre.'),
    'email': ?revisarCorreo(email),
    if (celular == null) 'telefono': errorTelefono,
    'password': ?revisarPassword(password),
    if (comuna == null) 'comuna': 'Elige tu comuna.',
    'barrio': ?revisarLargo(barrio, maxBarrio),
    if (!acepta) 'aceptaTerminos': errorTerminos,
  };
  if (errores.isNotEmpty) return (errores: errores, cuerpo: null);
  return (
    errores: errores,
    cuerpo: {
      'nombre': nombre.trim(),
      'email': email.trim(),
      'telefono': celular,
      'password': password,
      'comuna': comuna,
      if (barrio.trim().isNotEmpty) 'barrio': barrio.trim(),
      'aceptaTerminos': true,
    },
  );
}

const errorTerminos =
    'Para crear la cuenta debes aceptar los términos de uso y la política de '
    'privacidad.';

String? _revisarNombre(String nombre, String vacio) => largo(nombre) == 1
    ? 'Usa al menos 2 caracteres.'
    : revisarTexto(nombre, maxNombre, vacio);

/// Datos del comercio (RF-02) listos para enviar, o los errores por campo.
/// Las claves de los errores son las rutas del contrato
/// ("responsable.email", "local.horaCierre").
Resultado validarComercio({
  required String nombre,
  required String email,
  required String telefono,
  required String password,
  required String rut,
  required String patente,
  required String nombreComercial,
  required String direccion,
  required String? comuna,
  required String telefonoLocal,
  required String cierre,
  required String inicio,
  required String fin,
  required bool acepta,
}) {
  final celular = leerTelefono(telefono),
      celularLocal = leerTelefono(telefonoLocal);
  final rutLeido = leerRut(rut);
  final horaCierre = leerHora(cierre),
      horaInicio = leerHora(inicio),
      horaFin = leerHora(fin);
  const errorHora = 'Escribe una hora de 24 horas. Ejemplo: 20:30.';
  final errores = <String, String>{
    'responsable.nombre': ?revisarTexto(
      nombre,
      maxNombre,
      'Escribe el nombre del responsable.',
    ),
    'responsable.email': ?revisarCorreo(email),
    if (celular == null) 'responsable.telefono': errorTelefono,
    'responsable.password': ?revisarPassword(password),
    if (rut.trim().isEmpty)
      'rutComercial': 'Escribe el RUT del comercio.'
    else if (rutLeido == null)
      'rutComercial': 'Escribe el RUT con guion. Ejemplo: 76543210-3.'
    else if (!rutValido(rutLeido))
      'rutComercial': 'RUT inválido.',
    if (patente.trim().isEmpty)
      'credencialHabilitante.numero': 'Escribe el número de patente comercial.',
    'local.nombreComercial': ?revisarTexto(
      nombreComercial,
      maxNombre,
      'Escribe el nombre del local.',
    ),
    'local.direccion': ?revisarTexto(
      direccion,
      maxDireccion,
      'Escribe la dirección de retiro.',
    ),
    if (comuna == null) 'local.comuna': 'Elige la comuna del local.',
    if (celularLocal == null) 'local.telefonoContacto': errorTelefono,
    if (horaCierre == null) 'local.horaCierre': errorHora,
    if (horaInicio == null) 'local.horarioHabitualRetiro.inicio': errorHora,
    if (horaFin == null)
      'local.horarioHabitualRetiro.fin': errorHora
    else if (horaInicio != null && horaFin.compareTo(horaInicio) <= 0)
      'local.horarioHabitualRetiro.fin': 'Debe terminar después de empezar.'
    else if (horaCierre != null && horaFin.compareTo(horaCierre) > 0)
      'local.horarioHabitualRetiro.fin':
          'Debe terminar a más tardar a la hora de cierre ($horaCierre).',
    if (!acepta) 'aceptaTerminos': errorTerminos,
  };
  if (errores.isNotEmpty) return (errores: errores, cuerpo: null);
  return (
    errores: errores,
    cuerpo: {
      'responsable': {
        'nombre': nombre.trim(),
        'email': email.trim(),
        'telefono': celular,
        'password': password,
      },
      'rutComercial': rutLeido,
      'credencialHabilitante': {
        'tipo': 'PATENTE_COMERCIAL',
        'numero': patente.trim(),
      },
      'local': {
        'nombreComercial': nombreComercial.trim(),
        'direccion': direccion.trim(),
        'comuna': comuna,
        'telefonoContacto': celularLocal,
        'horaCierre': horaCierre,
        'horarioHabitualRetiro': {'inicio': horaInicio, 'fin': horaFin},
      },
      'aceptaTerminos': true,
    },
  );
}

/// Textos de la SRS para los errores con código propio (RF-01 y RF-02).
const _textos = {
  'EMAIL_YA_REGISTRADO': 'El correo ya está registrado.',
  'RUT_INVALIDO': 'RUT inválido.',
  'RUT_YA_REGISTRADO': 'Este RUT ya tiene una cuenta.',
  'FUERA_DE_ZONA_PILOTO': 'Salva Bolsa opera solo en Temuco y Padre Las Casas.',
  'DIRECCION_NO_ENCONTRADA':
      'No pudimos ubicar la dirección. Corrígela e inténtalo de nuevo.',
  'CREDENCIAL_HABILITANTE_INVALIDA':
      'La patente comercial no cumple el formato requerido.',
  'PASSWORD_NO_CUMPLE':
      'La contraseña debe tener al menos 8 caracteres con letras y números.',
  'HORARIO_POSTERIOR_AL_CIERRE':
      'El horario de retiro debe terminar a más tardar a la hora de cierre.',
  'VENTANA_INVALIDA': 'El horario de retiro debe terminar después de empezar.',
  'TERMINOS_NO_ACEPTADOS': errorTerminos,
};

/// Ubica un error del servidor junto a su campo (RF-01 A2): devuelve la
/// clave del campo y el texto, o null si el error es de toda la página.
/// Los 400 traen un motivo técnico; se usa el texto propio del campo.
(String, String)? campoDelServidor(
  ErrorApi e,
  Iterable<String> campos, {
  Map<String, String> textos400 = const {},
}) {
  if (e.estado != 400 && e.estado != 409 && e.estado != 422) return null;
  for (final campo in e.campos) {
    // "local.horarioHabitualRetiro" se muestra en el fin del horario.
    final clave = campos.contains(campo)
        ? campo
        : campos.lastWhere((c) => c.startsWith('$campo.'), orElse: () => '');
    if (clave.isEmpty) continue;
    if (e.estado == 400) {
      return (clave, textos400[clave] ?? 'Revisa este dato.');
    }
    return (clave, _textos[e.codigo] ?? _conPunto(e.mensaje));
  }
  return null;
}

/// Texto de un error para mostrarlo arriba del botón.
String textoError(ErrorApi e) => _textos[e.codigo] ?? _conPunto(e.mensaje);

String _conPunto(String texto) =>
    RegExp(r'[.!?…]$').hasMatch(texto) ? texto : '$texto.';

/// Mensaje de bloqueo con la hora de desbloqueo, si está disponible.
String mensajeCuentaBloqueada(ErrorApi e) {
  final mensaje = _conPunto(e.mensaje);
  final hasta = DateTime.tryParse(e.detalles['desbloqueoEn'] ?? '');
  return hasta == null
      ? mensaje
      : '$mensaje Podrás intentar de nuevo a las ${hora(hasta)}.';
}
