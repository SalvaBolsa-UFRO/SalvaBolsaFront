import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/credenciales_guardadas.dart';

/// Credenciales de retiro cifradas en el teléfono (RNF-16). Un índice con los
/// pedidos guardados permite borrarlas todas; el dueño evita que otra persona
/// vea las del usuario anterior. Las operaciones van en fila: un guardado sin
/// esperar no puede reescribir el índice después de un borrado.
class CredencialesSeguras implements AlmacenCredenciales {
  CredencialesSeguras(this._almacen);
  final FlutterSecureStorage _almacen;
  static const _indice = 'credenciales.indice', _dueno = 'credenciales.dueno';
  Future<void> _fila = Future.value();

  Future<T> _enFila<T>(Future<T> Function() operacion) {
    final resultado = _fila.then((_) => operacion());
    _fila = resultado.then((_) {}, onError: (_) {});
    return resultado;
  }

  String _clave(String pedidoId) => 'credencial.$pedidoId';

  Future<Set<String>> _ids() async {
    final texto = await _almacen.read(key: _indice);
    if (texto == null) return {};
    return {for (final id in jsonDecode(texto) as List) id as String};
  }

  Future<void> _borrar() async {
    for (final id in await _ids()) {
      await _almacen.delete(key: _clave(id));
    }
    await _almacen.delete(key: _indice);
  }

  @override
  Future<void> guardar(String pedidoId, String json) => _enFila(() async {
    await _almacen.write(key: _clave(pedidoId), value: json);
    final ids = await _ids()
      ..add(pedidoId);
    await _almacen.write(key: _indice, value: jsonEncode(ids.toList()));
  });

  @override
  Future<String?> leer(String pedidoId) =>
      _enFila(() => _almacen.read(key: _clave(pedidoId)));

  @override
  Future<Map<String, String>> todas() => _enFila(() async {
    final todas = <String, String>{};
    for (final id in await _ids()) {
      final json = await _almacen.read(key: _clave(id));
      if (json != null) todas[id] = json;
    }
    return todas;
  });

  @override
  Future<void> borrarTodo() => _enFila(_borrar);

  @override
  Future<void> paraUsuario(String? usuarioId) => _enFila(() async {
    if (await _almacen.read(key: _dueno) == usuarioId) return;
    await _borrar();
    if (usuarioId == null) {
      await _almacen.delete(key: _dueno);
    } else {
      await _almacen.write(key: _dueno, value: usuarioId);
    }
  });
}
