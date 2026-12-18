import 'package:geolocator/geolocator.dart';

import '../models/bolsa_cercana.dart';

bool _concedido(LocationPermission permiso) =>
    permiso == LocationPermission.whileInUse ||
    permiso == LocationPermission.always;

/// Consulta el permiso actual sin abrir el diálogo del sistema.
Future<bool> permisoGps() async {
  try {
    return _concedido(await Geolocator.checkPermission());
  } on Exception {
    return false;
  }
}

/// Una lectura en primer plano. Sin posición, Descubrir usa la comuna.
Future<Posicion?> posicionGps() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (!_concedido(permiso)) return null;
    final posicion = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 10),
      ),
    );
    return Posicion(posicion.latitude, posicion.longitude);
  } on Exception {
    return null;
  }
}
