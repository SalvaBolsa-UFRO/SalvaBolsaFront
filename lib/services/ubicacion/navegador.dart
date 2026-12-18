import 'dart:async';
import 'dart:js_interop';

import '../../models/bolsa_cercana.dart';

@JS('navigator.geolocation')
external _Geolocalizacion? get _geolocalizacion;

extension type _Geolocalizacion(JSObject _) implements JSObject {
  external void getCurrentPosition(
    JSFunction exito,
    JSFunction fallo,
    _Opciones opciones,
  );
}

extension type _Respuesta(JSObject _) implements JSObject {
  external _Coordenadas get coords;
}

extension type _Coordenadas(JSObject _) implements JSObject {
  external double get latitude;
  external double get longitude;
}

extension type _Opciones._(JSObject _) implements JSObject {
  external factory _Opciones({int timeout, int maximumAge});
}

/// Pide la ubicación; el navegador pregunta antes a la persona. Devuelve
/// null si no se puede obtener (sin permiso, sin señal o sin soporte).
Future<Posicion?> obtenerPosicion() {
  final geolocalizacion = _geolocalizacion;
  if (geolocalizacion == null) return Future.value();
  final listo = Completer<Posicion?>();
  void terminar(Posicion? posicion) {
    if (!listo.isCompleted) listo.complete(posicion);
  }

  try {
    geolocalizacion.getCurrentPosition(
      ((_Respuesta r) => terminar(
        Posicion(r.coords.latitude, r.coords.longitude),
      )).toJS,
      ((JSAny? _) => terminar(null)).toJS,
      _Opciones(timeout: 10000, maximumAge: 60000),
    );
  } catch (_) {
    terminar(null);
  }
  return listo.future;
}

@JS('navigator.permissions')
external _Permisos? get _permisos;

extension type _Permisos(JSObject _) implements JSObject {
  external JSPromise<_EstadoPermiso> query(_Consulta consulta);
}

extension type _Consulta._(JSObject _) implements JSObject {
  external factory _Consulta({String name});
}

extension type _EstadoPermiso(JSObject _) implements JSObject {
  external String get state;
}

/// Si la persona ya dio permiso de ubicación a la web. No abre ninguna
/// pregunta del navegador; ante cualquier duda responde false.
Future<bool> permisoConcedido() async {
  final permisos = _permisos;
  if (permisos == null) return false;
  try {
    final estado = await permisos.query(_Consulta(name: 'geolocation')).toDart;
    return estado.state == 'granted';
  } catch (_) {
    return false;
  }
}
