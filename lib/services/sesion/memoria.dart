/// Fuera del navegador: el acceso vive en memoria. En el teléfono,
/// `configurarMovil()` lo carga del almacén cifrado antes de arrancar y
/// asigna [alGuardar] para mantenerlo al día.
String? accesoGuardado;

/// Se llama con cada cambio del acceso guardado (null = borrar). Solo en el
/// teléfono; sin él, el acceso vive en memoria.
Future<void> Function(String? valor)? alGuardar;

// Las escrituras van en fila: un borrado no se adelanta a un guardado.
Future<void>? _enCurso;

String? leerAcceso() => accesoGuardado;
void guardarAcceso(String? token) {
  accesoGuardado = token;
  final guardar = alGuardar;
  if (guardar == null) return;
  _enCurso = (_enCurso ?? Future.value())
      .then((_) => guardar(token))
      .catchError((_) {});
}

/// Termina cuando el almacén del teléfono tiene el último cambio.
Future<void> accesoAlDia() => _enCurso ?? Future.value();
