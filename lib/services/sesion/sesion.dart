import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'almacen.dart';

/// Resultado de pedir un acceso nuevo con el de renovación.
enum Renovacion { lista, rechazada, sinConexion }

/// Sesión abierta en esta pestaña (RF-03).
///
/// Guarda el acceso y el código de renovación en sessionStorage: sobrevive a
/// recargar la página, pero no a cerrar la pestaña. Cierra la sesión tras el
/// tiempo de inactividad que fija el servidor (RNF: 30 minutos para vecinos y
/// 12 horas para comercios); solo cuentan como actividad las peticiones al
/// servidor, igual que en el backend. Antes de que venza el acceso, pide otro
/// si hubo actividad.
class Sesion extends ChangeNotifier {
  Sesion() {
    final guardado = leerAcceso();
    if (guardado != null) _restaurar(guardado);
  }

  /// Margen para renovar antes de que venza el acceso.
  static const margen = Duration(seconds: 60);

  String? token, rol, renovacion;

  /// Usuario dueño del acceso (claim `sub`).
  String? usuario;
  bool vencida = false;
  DateTime? _vence;
  Duration _duracion = Duration.zero;
  DateTime _actividad = clock.now();
  Timer? _alarma;
  Future<Renovacion>? _enCurso;

  /// Lo asigna el cliente HTTP: pide un acceso nuevo al servidor.
  Future<Renovacion> Function(String renovacion)? renovador;

  /// Abre la sesión con el acceso que entregó el servidor.
  bool entrar(String acceso, {String? renovacion}) =>
      _abrir(acceso, renovacion, activo: true);

  /// Marca actividad: el cliente la llama en cada petición con sesión.
  void actividad() => _actividad = clock.now();

  /// Espera la renovación en curso, si la hay, para no enviar un acceso viejo.
  Future<void> esperarRenovacion() async {
    final pendiente = _enCurso;
    if (pendiente != null) await pendiente;
  }

  void cerrar({bool vencio = false}) {
    _alarma?.cancel();
    _alarma = null;
    token = rol = renovacion = usuario = null;
    _vence = null;
    vencida = vencio;
    guardarAcceso(null);
    notifyListeners();
  }

  void _restaurar(String guardado) {
    String acceso = guardado;
    String? codigo;
    if (guardado.startsWith('{')) {
      try {
        final datos = jsonDecode(guardado);
        acceso = datos['acceso'] as String;
        codigo = datos['renovacion'] as String?;
      } catch (_) {
        cerrar(vencio: true);
        return;
      }
    }
    _abrir(acceso, codigo, activo: true);
  }

  bool _abrir(String acceso, String? codigo, {required bool activo}) {
    try {
      final partes = acceso.split('.');
      if (partes.length != 3) throw const FormatException();
      final datos = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
      );
      if (datos is! Map) throw const FormatException();
      final tipo = datos['rol'];
      final exp = datos['exp'];
      final iat = datos['iat'];
      if (!['VECINO', 'COMERCIANTE'].contains(tipo) || exp is! int) {
        throw const FormatException();
      }
      final vence = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      final ahora = clock.now();
      if (!vence.isAfter(ahora)) throw const FormatException();
      token = acceso;
      rol = tipo;
      usuario = datos['sub'] is String ? datos['sub'] as String : null;
      renovacion = codigo;
      vencida = false;
      _vence = vence;
      _duracion = iat is int
          ? vence.difference(DateTime.fromMillisecondsSinceEpoch(iat * 1000))
          : vence.difference(ahora);
      if (activo) _actividad = ahora;
      guardarAcceso(
        codigo == null
            ? acceso
            : jsonEncode({'acceso': acceso, 'renovacion': codigo}),
      );
      _programar();
      notifyListeners();
      return true;
    } on FormatException {
      cerrar(vencio: true);
      return false;
    }
  }

  /// Programa lo próximo que debe pasar: renovar o cerrar por inactividad.
  void _programar() {
    _alarma?.cancel();
    final vence = _vence;
    if (vence == null) return;
    final ahora = clock.now();
    // Sin código de renovación (accesos de prueba), la sesión dura lo que
    // dura el acceso.
    if (renovacion == null) {
      _alarma = Timer(vence.difference(ahora), () => cerrar(vencio: true));
      return;
    }
    final limite = _actividad.add(_duracion);
    final renovar = vence.subtract(margen);
    final proximo = limite.isBefore(renovar) ? limite : renovar;
    final espera = proximo.difference(ahora);
    _alarma = Timer(espera.isNegative ? Duration.zero : espera, _revisar);
  }

  Future<void> _revisar() async {
    final ahora = clock.now(), vence = _vence;
    if (vence == null) return;
    final limite = _actividad.add(_duracion);
    if (!ahora.isBefore(limite)) {
      cerrar(vencio: true);
      return;
    }
    // Solo se renueva si hubo actividad después de emitirse el acceso: si
    // no, el límite por inactividad llega antes que el vencimiento.
    if (limite.isAfter(vence.add(_holgura))) {
      await _renovar();
    } else {
      _alarma = Timer(limite.difference(ahora), _revisar);
    }
  }

  /// Diferencia de reloj tolerada entre la emisión y la entrada.
  static const _holgura = Duration(seconds: 5);

  Future<void> _renovar() async {
    final codigo = renovacion, pedir = renovador, actual = token;
    if (codigo == null || pedir == null) {
      cerrar(vencio: true);
      return;
    }
    final resultado = await (_enCurso ??= pedir(codigo));
    _enCurso = null;
    // Si mientras tanto se cerró o se abrió otra sesión, no se toca.
    if (token == null) return;
    if (token != actual) return;
    switch (resultado) {
      case Renovacion.lista:
        // nuevoAcceso ya la reemplazó.
        break;
      case Renovacion.rechazada:
        cerrar(vencio: true);
      case Renovacion.sinConexion:
        final vence = _vence!;
        if (!clock.now().isBefore(vence)) {
          cerrar(vencio: true);
        } else {
          _alarma = Timer(const Duration(seconds: 15), _revisar);
        }
    }
  }

  /// La usa el renovador al recibir el acceso nuevo. No cuenta como
  /// actividad del usuario.
  void nuevoAcceso(String acceso, String codigo) =>
      _abrir(acceso, codigo, activo: false);

  @override
  void dispose() {
    _alarma?.cancel();
    super.dispose();
  }
}
