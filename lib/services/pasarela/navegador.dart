import 'dart:js_interop';

@JS('location')
external _Ubicacion get _ubicacion;

extension type _Ubicacion(JSObject _) implements JSObject {
  external String get origin;
  external void assign(String url);
}

/// Dirección base de la web, para que la pasarela sepa a dónde volver.
String origenWeb() => _ubicacion.origin;

/// La pasarela se abre en la misma pestaña: así la sesión de la pestaña
/// sigue al volver.
Future<bool> irAPasarela(String url) async {
  _ubicacion.assign(url);
  return true;
}
