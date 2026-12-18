import '../models/pedido.dart';
import 'cliente.dart';

const porPagina = 10;

/// Mis rescates del vecino (#41).
extension Pedidos on Cliente {
  /// La web cuenta las páginas desde 1; el backend, desde 0.
  Future<PaginaPedidos> listarPedidos(
    GrupoPedidos grupo,
    int pagina, {
    String? estado,
  }) async {
    final filtros = {
      'grupo': grupo == GrupoPedidos.activos ? 'ACTIVOS' : 'HISTORIAL',
      'page': '${pagina - 1}',
      'size': '$porPagina',
      'estado': ?estado,
    };
    final datos = await pedir(
      '/vecinos/me/pedidos?${Uri(queryParameters: filtros).query}',
    );
    return PaginaPedidos.fromJson(datos as Map<String, dynamic>);
  }
}
