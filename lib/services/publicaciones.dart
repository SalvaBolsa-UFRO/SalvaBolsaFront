import 'dart:math';

import '../models/publicacion.dart';
import 'cliente.dart';

/// Publicaciones del comercio (#18–23).
extension Publicaciones on Cliente {
  static const _ruta = '/comercios/me/publicaciones';
  String _de(String id) => '$_ruta/${Uri.encodeComponent(id)}';

  /// Copia los datos de una publicación anterior (#22). No publica nada.
  Future<BorradorSimilar> obtenerBorradorSimilar(String id) async =>
      BorradorSimilar.fromJson(await pedir('${_de(id)}/similar'));

  /// Revisa los datos y calcula el resumen del paso 2 (#18). No publica.
  Future<Previsualizacion> previsualizarPublicacion(
    Map<String, dynamic> datos,
  ) async => Previsualizacion.fromJson(
    await pedir('$_ruta/previsualizacion', metodo: 'POST', cuerpo: datos),
  );

  /// Publica las bolsas (#19). La misma [clave] en un reintento no publica
  /// dos veces.
  Future<PublicacionComercio> publicarBolsas(
    Map<String, dynamic> datos, {
    required String clave,
  }) async => PublicacionComercio.fromJson(
    await pedir(
      _ruta,
      metodo: 'POST',
      cuerpo: {...datos, 'declaracionSanitaria': true},
      cabeceras: {'X-Idempotency-Key': clave},
    ),
  );

  /// Publicaciones de un día, "AAAA-MM-DD" en Chile (#20). Páginas desde 0.
  Future<PaginaPublicaciones> listarPublicaciones({
    required String fecha,
    int pagina = 0,
    int tamano = 20,
  }) async => PaginaPublicaciones.fromJson(
    await pedir('$_ruta?fecha=$fecha&page=$pagina&size=$tamano'),
  );

  /// Una publicación propia (#21).
  Future<PublicacionComercio> obtenerPublicacion(String id) async =>
      PublicacionComercio.fromJson(await pedir(_de(id)));

  /// Despublica hasta [cantidad] bolsas disponibles (#23).
  Future<Despublicadas> despublicarBolsas(String id, int cantidad) async =>
      Despublicadas.fromJson(
        await pedir(
          '${_de(id)}/despublicar',
          metodo: 'POST',
          cuerpo: {'cantidad': cantidad},
        ),
      );

  /// Cierre y horario habitual del local (#10). Null si no se pudo leer:
  /// el servidor igual revisa el cierre al previsualizar.
  Future<HorarioLocal?> obtenerHorarioLocal() async {
    try {
      return HorarioLocal.fromJson(await pedir('/comercios/me'));
    } catch (_) {
      return null;
    }
  }
}

/// Clave de idempotencia: UUID v4 al azar.
String claveNueva([Random? azar]) {
  final r = azar ?? Random.secure();
  final b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
