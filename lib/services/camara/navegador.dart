import 'dart:js_interop';

@JS('navigator.mediaDevices')
external _DispositivosMultimedia? get _dispositivosMultimedia;

extension type _DispositivosMultimedia(JSObject _) implements JSObject {
  external JSPromise<JSArray<_Dispositivo>> enumerateDevices();
}

extension type _Dispositivo(JSObject _) implements JSObject {
  external String get kind;
}

/// Detecta si hay cámara sin pedir permiso ni abrirla.
Future<bool> hayCamara() async {
  try {
    final dispositivosMultimedia = _dispositivosMultimedia;
    if (dispositivosMultimedia == null) return false;
    final dispositivos = await dispositivosMultimedia.enumerateDevices().toDart;
    return dispositivos.toDart.any(
      (dispositivo) => dispositivo.kind == 'videoinput',
    );
  } catch (_) {
    return false;
  }
}
