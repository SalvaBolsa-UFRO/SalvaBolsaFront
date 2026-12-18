import '../../../models/vecino.dart';
import '../../../services/formato.dart';

const maxNombre = 80, maxBarrio = 80;

/// Minutos que ofrece la base del equipo. El contrato no tiene una ruta para
/// consultarlos; el backend rechaza (422) los que no estén habilitados.
const recordatorios = [15, 30, 60];

/// Incluye los minutos que ya tiene el vecino, aunque no estén en la lista.
List<int> opcionesRecordatorio(int actual) =>
    ({...recordatorios, actual}.toList()..sort());

typedef Resultado = ({
  Map<String, String> errores,
  Map<String, Object?>? cambios,
});

/// Solo los datos que cambiaron, o los errores de cada campo.
Resultado validarDatos({
  required String nombre,
  required String telefono,
  required String comuna,
  required String barrio,
  required Perfil perfil,
}) {
  final errores = <String, String>{};
  final celular = leerTelefono(telefono);
  final errorNombre = revisarTexto(nombre, maxNombre, 'Escribe tu nombre.');
  final errorBarrio = revisarLargo(barrio, maxBarrio);
  if (errorNombre != null) errores['nombre'] = errorNombre;
  if (celular == null) {
    errores['telefono'] = 'Escribe un celular chileno. Ejemplo: 9 1234 5678.';
  }
  if (errorBarrio != null) errores['barrio'] = errorBarrio;
  if (errores.isNotEmpty) return (errores: errores, cambios: null);

  final cambios = <String, Object?>{};
  if (nombre.trim() != perfil.nombre) cambios['nombre'] = nombre.trim();
  if (celular != perfil.telefono) cambios['telefono'] = celular;
  if (comuna != perfil.comuna) cambios['comuna'] = comuna;
  if (barrio.trim() != (perfil.barrio ?? '')) cambios['barrio'] = barrio.trim();
  return (errores: errores, cambios: cambios);
}

/// Las preferencias se envían juntas, como pide el contrato.
Resultado validarPreferencias({
  required int minutos,
  required List<String> elegidos,
  required Perfil perfil,
}) {
  if (elegidos.isEmpty) {
    return (
      errores: {'canales': 'Elige al menos una forma de avisarte.'},
      cambios: null,
    );
  }
  final actual = perfil.preferencias;
  final cambioCanales =
      elegidos.length != actual.canales.length ||
      elegidos.any((c) => !actual.canales.contains(c));
  final cambio = minutos != actual.anticipacionRecordatorioMin || cambioCanales;
  // Se envían en el orden de la pantalla.
  final ordenados = [
    for (final c in canales.keys)
      if (elegidos.contains(c)) c,
  ];
  return (
    errores: const <String, String>{},
    cambios: cambio
        ? {'preferencias': Preferencias(minutos, ordenados).toJson()}
        : <String, Object?>{},
  );
}
