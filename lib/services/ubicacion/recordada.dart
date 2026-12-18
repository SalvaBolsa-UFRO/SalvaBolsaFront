import '../../models/bolsa_cercana.dart';
import 'ubicacion.dart';

/// Última ubicación usada en Descubrir. Solo en memoria: se pierde al
/// recargar y no va en la dirección ni en el almacenamiento.
class UbicacionRecordada {
  UbicacionRecordada._();
  static Posicion? _posicion;
  static bool _descartada = false;

  /// Descubrir encontró la posición.
  static void recordar(Posicion posicion) {
    _posicion = posicion;
    _descartada = false;
  }

  /// La persona eligió no usar su ubicación (comuna del perfil o elegida).
  static void descartar() {
    _posicion = null;
    _descartada = true;
  }

  /// Vuelve al estado inicial (pruebas).
  static void olvidar() {
    _posicion = null;
    _descartada = false;
  }

  /// Posición para el detalle de una bolsa, sin abrir preguntas nuevas: la
  /// recordada o, si [siNoHay] y ya hay permiso (p. ej. tras recargar), la
  /// actual.
  static Future<Posicion?> sinPreguntar({bool siNoHay = true}) async {
    if (_posicion case final p?) return p;
    if (!siNoHay || _descartada || !await permisoConcedido()) return null;
    final encontrada = await obtenerPosicion();
    if (encontrada != null && !_descartada) _posicion = encontrada;
    return encontrada;
  }
}
