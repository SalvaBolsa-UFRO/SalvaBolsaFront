import '../../models/bolsa_cercana.dart';

/// Fuera del navegador (pruebas): lo que respondería el navegador. Null
/// equivale a no dar permiso.
Future<Posicion?> Function() responderUbicacion = () async => null;

Future<Posicion?> obtenerPosicion() => responderUbicacion();

/// Fuera del navegador (pruebas): si la persona ya dio permiso de ubicación.
Future<bool> Function() responderPermiso = () async => false;

Future<bool> permisoConcedido() => responderPermiso();
