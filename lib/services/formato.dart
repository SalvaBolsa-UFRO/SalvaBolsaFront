// Formatos de Chile: pesos, fechas, celulares y textos.

import '../models/vecino.dart';

String _miles(int n) {
  final s = n.abs().toString();
  final partes = <String>[];
  for (var fin = s.length; fin > 0; fin -= 3) {
    partes.insert(0, s.substring(fin - 3 < 0 ? 0 : fin - 3, fin));
  }
  return '${n < 0 ? '-' : ''}${partes.join('.')}';
}

/// 9500 → "$9.500"
String pesos(int monto) =>
    monto < 0 ? '-\$${_miles(-monto)}' : '\$${_miles(monto)}';

/// Hora de Chile continental: UTC−3 en horario de verano (del primer sábado
/// de septiembre al primer sábado de abril, a las 24:00) y UTC−4 el resto.
DateTime horaChile(DateTime instante) {
  final utc = instante.toUtc();
  // El domingo que sigue al primer sábado del mes.
  DateTime primerDomingo(int anio, int mes) {
    var d = DateTime.utc(anio, mes);
    while (d.weekday != DateTime.saturday) {
      d = d.add(const Duration(days: 1));
    }
    return d.add(const Duration(days: 1));
  }

  // Los cambios ocurren a las 24:00 del sábado, hora local.
  final anio = utc.year;
  final finVerano = primerDomingo(anio, 4).add(const Duration(hours: 3));
  final inicioVerano = primerDomingo(anio, 9).add(const Duration(hours: 4));
  final verano = utc.isBefore(finVerano) || !utc.isBefore(inicioVerano);
  return utc.add(Duration(hours: verano ? -3 : -4));
}

// Abreviaturas de la Tabla 14 de la SRS ("24 sep").
const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

String _dos(int n) => n.toString().padLeft(2, '0');

/// "4 dic 2026, 14:05", en hora de Chile.
String fechaHora(DateTime instante) {
  final c = horaChile(instante);
  return '${c.day} ${_meses[c.month - 1]} ${c.year}, ${hora(instante)}';
}

/// "14:05", en hora de Chile y formato de 24 horas.
String hora(DateTime instante) {
  final c = horaChile(instante);
  return '${_dos(c.hour)}:${_dos(c.minute)}';
}

/// "24 sep", en hora de Chile: fechas del historial (Tabla 14).
String diaMes(DateTime instante) {
  final c = horaChile(instante);
  return '${c.day} ${_meses[c.month - 1]}';
}

/// "24 sep, 19:00–20:15": ventana de retiro con guion largo (Tabla 14).
String ventanaRetiro(DateTime inicio, DateTime fin) {
  final mismoDia = diaMes(inicio) == diaMes(fin);
  return '${diaMes(inicio)}, ${hora(inicio)}–'
      '${mismoDia ? '' : '${diaMes(fin)}, '}${hora(fin)}';
}

/// "9500" o "9.500" → 9500. Devuelve null si no es un monto entero mayor
/// que 0.
int? leerPesos(String texto) {
  final limpio = texto.trim().replaceFirst(RegExp(r'^\$\s*'), '');
  if (!RegExp(r'^(\d+|\d{1,3}(\.\d{3})+)$').hasMatch(limpio)) return null;
  final digitos = limpio.replaceAll('.', '');
  if (digitos.length > 15) return null;
  final monto = int.parse(digitos);
  return monto > 0 ? monto : null;
}

/// "+56912345678" → "+56 9 1234 5678"
String telefono(String numero) {
  final m = RegExp(r'^(\+56)(9)(\d{4})(\d{4})$').firstMatch(numero);
  return m == null ? numero : '${m[1]} ${m[2]} ${m[3]} ${m[4]}';
}

/// "9 1234 5678" o "+56 9 1234 5678" → "+56912345678". Null si no es un
/// celular chileno.
String? leerTelefono(String texto) {
  final m = RegExp(r'^(?:\+?56)?(9\d{8})$')
      .firstMatch(texto.replaceAll(RegExp(r'[\s().-]'), ''));
  return m == null ? null : '+56${m[1]}';
}

/// Dónde busca bolsas el vecino: "Pueblo Nuevo, Temuco" o "Temuco".
String zona({String? barrio, required String comuna}) => [
  barrio?.trim(),
  comunas[comuna] ?? comuna,
].whereType<String>().where((s) => s.isNotEmpty).join(', ');

/// "Camila Rojas Muñoz" → "CR"
String iniciales(String nombre) => nombre
    .trim()
    .split(RegExp(r'\s+'))
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
    .join();

/// Cuenta letras igual que el backend: un emoji vale uno.
int largo(String texto) => texto.trim().runes.length;

/// Error de un texto obligatorio, o null si está bien.
String? revisarTexto(String texto, int maximo, String vacio) =>
    largo(texto) == 0 ? vacio : revisarLargo(texto, maximo);

String? revisarLargo(String texto, int maximo) =>
    largo(texto) > maximo ? 'Usa $maximo caracteres como máximo.' : null;

/// Instante → "19:05": la hora de Chile tal como se escribe en un campo de
/// hora.
String horaDeCampo(DateTime instante) {
  final c = horaChile(instante);
  return '${_dos(c.hour)}:${_dos(c.minute)}';
}

/// "19:05", "9:05" o "1905" → "19:05" o "09:05". Null si no es una hora de
/// 24 horas.
String? leerHora(String texto) {
  final m = RegExp(r'^(\d{1,2}):?(\d{2})$').firstMatch(texto.trim());
  if (m == null) return null;
  final hora = int.parse(m[1]!), minuto = int.parse(m[2]!);
  if (hora > 23 || minuto > 59) return null;
  return '${_dos(hora)}:${_dos(minuto)}';
}

/// Horario con guion largo, como pide la SRS: "19:00–20:15".
String ventanaHoraria(DateTime inicio, DateTime fin) =>
    '${hora(inicio)}–${hora(fin)}';

/// 350 → "350 m"; 1249 → "1,2 km".
String distancia(int metros) {
  if (metros < 1000) return '$metros m';
  final decimas = (metros + 50) ~/ 100;
  return '${_miles(decimas ~/ 10)},${decimas % 10} km';
}

/// "12.345.678-k" → "12345678-K", como lo pide el contrato. Null si el
/// formato o el dígito verificador no calzan.
String? leerRut(String texto) {
  final limpio = texto.replaceAll(RegExp(r'[\s.]'), '').toUpperCase();
  final m = RegExp(r'^(\d{7,8})-([\dK])$').firstMatch(limpio);
  if (m == null) return null;
  var suma = 0, factor = 2;
  for (final c in m[1]!.split('').reversed) {
    suma += int.parse(c) * factor;
    factor = factor == 7 ? 2 : factor + 1;
  }
  final resto = 11 - suma % 11;
  final dv = resto == 11
      ? '0'
      : resto == 10
      ? 'K'
      : '$resto';
  return dv == m[2] ? limpio : null;
}

/// Lunes de la semana de un día "2026-12-04" → "2026-11-30". Null si el
/// texto no es una fecha que exista.
String? lunesDe(String dia) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(dia);
  if (m == null) return null;
  final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  if (_dia(d) != dia) return null; // 2026-02-30, por ejemplo.
  return _dia(d.subtract(Duration(days: d.weekday - 1)));
}

/// Suma [dias] a un día "2026-11-30".
String sumarDias(String dia, int dias) =>
    _dia(DateTime.parse('${dia}T00:00:00Z').add(Duration(days: dias)));

/// Día "2026-12-04" → "4 dic 2026". Null si no es una fecha que exista.
String? diaEscrito(String dia) {
  if (lunesDe(dia) == null) return null;
  final d = DateTime.parse('${dia}T00:00:00Z');
  return '${d.day} ${_meses[d.month - 1]} ${d.year}';
}

String _dia(DateTime d) => '${d.year}-${_dos(d.month)}-${_dos(d.day)}';

/// Día de Chile, "2026-12-04".
String fechaChile(DateTime instante) {
  final c = horaChile(instante);
  return '${c.year}-${_dos(c.month)}-${_dos(c.day)}';
}

/// "19:00" de hoy en Chile → "2026-12-04T19:00:00-03:00", con la zona del
/// día de [ahora].
String instanteDeHoy(String horaMinuto, DateTime ahora) {
  final desfase = horaChile(ahora).difference(ahora.toUtc()).inHours;
  final signo = desfase < 0 ? '-' : '+';
  return '${fechaChile(ahora)}T$horaMinuto:00$signo${_dos(desfase.abs())}:00';
}
