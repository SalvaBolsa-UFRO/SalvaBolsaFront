import 'dart:js_interop';

@JS('sessionStorage')
external _Storage get _almacen;

extension type _Storage(JSObject _) implements JSObject {
  external JSString? getItem(JSString clave);
  external void setItem(JSString clave, JSString valor);
  external void removeItem(JSString clave);
}

final _clave = 'salvabolsa.sesion'.toJS;
String? leerAcceso() => _almacen.getItem(_clave)?.toDart;
void guardarAcceso(String? token) {
  if (token == null) {
    _almacen.removeItem(_clave);
  } else {
    _almacen.setItem(_clave, token.toJS);
  }
}

/// En la pestaña se guarda al instante.
Future<void> accesoAlDia() async {}
