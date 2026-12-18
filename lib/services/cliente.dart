import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sesion/sesion.dart';

const direccionApi = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8000/api/v1',
);

class ErrorApi implements Exception {
  const ErrorApi(
    this.estado,
    this.codigo,
    this.mensaje, {
    this.campos = const [],
    this.detalles = const {},
  });
  final int estado;
  final String codigo, mensaje;

  /// Campos que el servidor señala en `details` ("email", "local.direccion").
  final List<String> campos;

  /// Detalles del error (`details` del contrato): campo → valor.
  final Map<String, String> detalles;
}

/// Si el servidor no contesta en este plazo, se avisa en vez de esperar sin fin.
const esperaMaxima = Duration(seconds: 20);

const errorSinRespuesta = ErrorApi(
  0,
  'SIN_RESPUESTA',
  'El servidor no responde. Intenta de nuevo en un momento.',
);

const errorInesperado = ErrorApi(
  0,
  'ERROR_DESCONOCIDO',
  'Ocurrió un error inesperado.',
);

/// Cualquier falla como ErrorApi, para mostrar su mensaje.
ErrorApi comoErrorApi(Object fallo) =>
    fallo is ErrorApi ? fallo : errorInesperado;

class Cliente {
  Cliente(
    this.sesion,
    this.httpCliente, {
    String direccion = direccionApi,
    this.espera = esperaMaxima,
  }) : base = direccion.replaceFirst(RegExp(r'/+$'), '') {
    sesion.renovador = _renovar;
  }
  final Sesion sesion;
  final http.Client httpCliente;
  final String base;
  final Duration espera;

  Future<http.Response> _enviar(http.BaseRequest solicitud) async =>
      http.Response.fromStream(await httpCliente.send(solicitud));

  Future<dynamic> pedir(
    String ruta, {
    String metodo = 'GET',
    Object? cuerpo,
    bool autenticado = true,
    Map<String, String> cabeceras = const {},
  }) async {
    if (autenticado) await sesion.esperarRenovacion();
    final token = autenticado ? sesion.token : null;
    if (token != null) sesion.actividad();
    final solicitud = http.Request(metodo, Uri.parse(base + ruta))
      ..headers.addAll(cabeceras);
    if (token != null) solicitud.headers['Authorization'] = 'Bearer $token';
    solicitud.headers.addAll(cabeceras);
    if (cuerpo != null) {
      solicitud.headers['Content-Type'] = 'application/json; charset=utf-8';
      solicitud.bodyBytes = utf8.encode(jsonEncode(cuerpo));
    }
    late http.Response respuesta;
    try {
      respuesta = await _enviar(solicitud).timeout(espera);
    } on TimeoutException {
      throw errorSinRespuesta;
    } on http.ClientException {
      throw const ErrorApi(
        0,
        'SIN_CONEXION',
        'No se pudo conectar con el servidor.',
      );
    }
    if (respuesta.statusCode == 401 && token != null && token == sesion.token) {
      sesion.cerrar(vencio: true);
    }
    dynamic datos;
    if (respuesta.bodyBytes.isNotEmpty) {
      try {
        datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      } on FormatException {
        if (respuesta.statusCode < 400) {
          throw const ErrorApi(
            0,
            'RESPUESTA_INVALIDA',
            'No se pudo leer la respuesta.',
          );
        }
      }
    }
    if (respuesta.statusCode >= 400) {
      final error = datos is Map ? datos : {};
      final detalles = error['details'];
      throw ErrorApi(
        respuesta.statusCode,
        error['code'] ?? 'ERROR_DESCONOCIDO',
        error['message'] ?? 'Ocurrió un error inesperado.',
        campos: [
          if (detalles is List)
            for (final d in detalles)
              if (d is Map && d['campo'] is String) d['campo'] as String,
        ],
        detalles: {
          if (detalles is List)
            for (final d in detalles)
              if (d is Map && d['campo'] is String)
                d['campo'] as String: '${d['valor'] ?? ''}',
        },
      );
    }
    return datos;
  }

  /// Pide un acceso nuevo con el código de renovación (#6). No cuenta como
  /// actividad y no pasa por [pedir], para no cerrar la sesión dos veces.
  Future<Renovacion> _renovar(String codigo) async {
    try {
      final solicitud = http.Request('POST', Uri.parse('$base/auth/refresh'))
        ..headers['Content-Type'] = 'application/json; charset=utf-8'
        ..bodyBytes = utf8.encode(jsonEncode({'refreshToken': codigo}));
      final respuesta = await _enviar(solicitud).timeout(espera);
      if (respuesta.statusCode != 200) {
        return respuesta.statusCode >= 500
            ? Renovacion.sinConexion
            : Renovacion.rechazada;
      }
      final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      sesion.nuevoAcceso(datos['accessToken'], datos['refreshToken']);
      return sesion.token == datos['accessToken']
          ? Renovacion.lista
          : Renovacion.rechazada;
    } on TimeoutException {
      return Renovacion.sinConexion;
    } on http.ClientException {
      return Renovacion.sinConexion;
    } catch (_) {
      return Renovacion.rechazada;
    }
  }
}
