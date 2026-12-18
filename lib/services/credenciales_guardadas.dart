/// Credenciales de retiro guardadas para mostrarlas sin conexión (RNF-16).
/// En el teléfono se guardan cifradas; en la web y en las pruebas, en memoria.
abstract class AlmacenCredenciales {
  Future<void> guardar(String pedidoId, String json);
  Future<String?> leer(String pedidoId);

  /// Todas las guardadas: pedido → credencial en JSON.
  Future<Map<String, String>> todas();

  /// Al cerrar sesión: no quedan credenciales de otra persona.
  Future<void> borrarTodo();

  /// Al entrar: si las guardadas son de otro usuario, se borran.
  Future<void> paraUsuario(String? usuarioId);
}

class CredencialesEnMemoria implements AlmacenCredenciales {
  final _guardadas = <String, String>{};
  String? _dueno;

  @override
  Future<void> guardar(String pedidoId, String json) async =>
      _guardadas[pedidoId] = json;

  @override
  Future<String?> leer(String pedidoId) async => _guardadas[pedidoId];

  @override
  Future<Map<String, String>> todas() async => {..._guardadas};

  @override
  Future<void> borrarTodo() async => _guardadas.clear();

  @override
  Future<void> paraUsuario(String? usuarioId) async {
    if (_dueno != usuarioId) _guardadas.clear();
    _dueno = usuarioId;
  }
}
