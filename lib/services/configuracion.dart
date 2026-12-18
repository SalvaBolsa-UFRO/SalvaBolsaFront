import 'dart:convert';

import 'package:http/http.dart' as http;

import 'cliente.dart';

/// Lee la URL de la API desde config.json y usa el respaldo ante cualquier falla.
/// Un apiUrl vacío indica que se debe usar el valor compilado.
Future<String> leerDireccionApi(
  http.Client cliente,
  Uri origen, {
  String respaldo = direccionApi,
  Duration espera = const Duration(seconds: 3),
}) async {
  try {
    final respuesta = await cliente
        .get(origen.resolve('config.json'))
        .timeout(espera);
    if (respuesta.statusCode != 200) return respaldo;

    final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (datos is! Map<String, dynamic>) return respaldo;

    final valor = datos['apiUrl'];
    if (valor is! String) return respaldo;

    final direccion = valor.trim();
    if (direccion.isEmpty) return respaldo;

    final uri = Uri.tryParse(direccion);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return respaldo;
    }

    return direccion.replaceFirst(RegExp(r'/+$'), '');
  } catch (_) {
    return respaldo;
  }
}
