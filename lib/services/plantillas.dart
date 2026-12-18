import '../models/plantilla.dart';
import 'cliente.dart';

/// Productos guardados del comercio (#13–17).
extension Plantillas on Cliente {
  static const _ruta = '/comercios/me/plantillas';
  String _de(String id) => '$_ruta/${Uri.encodeComponent(id)}';

  Future<List<Plantilla>> listarPlantillas({
    required bool incluirArchivadas,
  }) async {
    final datos = await pedir('$_ruta?incluirArchivadas=$incluirArchivadas');
    return [for (final p in datos as List) Plantilla.fromJson(p)];
  }

  Future<Plantilla> obtenerPlantilla(String id) async =>
      Plantilla.fromJson(await pedir(_de(id)));

  Future<Plantilla> crearPlantilla(DatosPlantilla datos) async =>
      Plantilla.fromJson(
        await pedir(_ruta, metodo: 'POST', cuerpo: datos.toJson()),
      );

  Future<Plantilla> editarPlantilla(String id, DatosPlantilla datos) async =>
      Plantilla.fromJson(
        await pedir(_de(id), metodo: 'PUT', cuerpo: datos.toJson()),
      );

  Future<void> archivarPlantilla(String id) =>
      pedir('${_de(id)}/archivar', metodo: 'POST');
}
