import '../models/comercio.dart';
import 'cliente.dart';

/// Datos del local del comercio (#10 y #11).
extension PerfilLocalServicio on Cliente {
  Future<PerfilLocal> obtenerPerfilLocal() async =>
      PerfilLocal.fromJson(await pedir('/comercios/me'));

  /// Envía solo los campos que cambiaron.
  Future<PerfilLocal> actualizarPerfilLocal(
    Map<String, Object?> cambios,
  ) async => PerfilLocal.fromJson(
    await pedir('/comercios/me', metodo: 'PATCH', cuerpo: cambios),
  );
}
