import '../models/bolsa_cercana.dart';
import '../models/detalle_bolsa.dart';
import 'cliente.dart';

const porPagina = 12;

/// Lo que se busca en Descubrir. La web cuenta las páginas desde 1.
class Busqueda {
  const Busqueda({
    this.posicion,
    this.comuna,
    this.texto = '',
    this.categorias = const [],
    this.pagina = 1,
  });
  final Posicion? posicion;
  final String? comuna;
  final String texto;
  final List<String> categorias;
  final int pagina;

  /// Ruta con sus parámetros. La posición vale más que la comuna; sin
  /// ninguna, el backend usa la comuna del perfil. El backend cuenta las
  /// páginas desde 0.
  String get ruta {
    final consulta = <String, Object>{
      'page': '${pagina - 1}',
      'size': '$porPagina',
      if (posicion != null) ...{
        'lat': '${posicion!.lat}',
        'lng': '${posicion!.lng}',
      } else
        'comuna': ?comuna,
      if (texto.isNotEmpty) 'q': texto,
      if (categorias.isNotEmpty) 'categorias': categorias,
    };
    return '/publicaciones/cercanas?${Uri(queryParameters: consulta).query}';
  }
}

/// Bolsas cercanas (#25). Consulta pública: con sesión envía el acceso y
/// el backend usa la comuna del perfil del vecino.
extension Descubrir on Cliente {
  Future<PaginaCercanas> listarCercanas(Busqueda busqueda) async =>
      PaginaCercanas.fromJson(await pedir(busqueda.ruta));
}

/// Detalle de una bolsa (#26, RF-19). Consulta pública. Con [posicion] el
/// backend mide la distancia desde ella; sin ella, desde la comuna del
/// perfil si hay sesión de vecino o desde [comuna] si viene. Sin ninguna,
/// no hay distancia.
extension DetalleDeBolsa on Cliente {
  Future<DetalleBolsa> obtenerDetalleBolsa(
    String id, {
    Posicion? posicion,
    String? comuna,
  }) async {
    final consulta = <String, String>{
      if (posicion != null) ...{
        'lat': '${posicion.lat}',
        'lng': '${posicion.lng}',
      } else
        'comuna': ?comuna,
    };
    final ruta = Uri(
      path: '/publicaciones/${Uri.encodeComponent(id)}',
      queryParameters: consulta.isEmpty ? null : consulta,
    ).toString();
    return DetalleBolsa.fromJson(await pedir(ruta));
  }
}
