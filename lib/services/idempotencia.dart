import 'dart:math';

final _azar = Random.secure();

/// UUID v4 para X-Idempotency-Key: si se repite la misma acción (doble clic
/// o reintento sin conexión), el backend responde lo mismo sin un segundo
/// efecto.
String claveIdempotencia() {
  final b = [for (var i = 0; i < 16; i++) _azar.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
