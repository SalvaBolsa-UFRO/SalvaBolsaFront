/// Fuera del navegador (pruebas): si hay una cámara disponible.
Future<bool> Function() responderCamara = () async => false;

Future<bool> hayCamara() => responderCamara();
