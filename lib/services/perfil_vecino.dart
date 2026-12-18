import 'package:flutter/foundation.dart';

import '../models/vecino.dart';
import 'cliente.dart';

/// Perfil de la cuenta abierta. Lo comparten el menú y las páginas del
/// vecino: así se pide una sola vez y, al guardar, el menú se actualiza.
/// Cada dato recuerda de qué sesión es, para no mostrar el de otra cuenta.
class PerfilVecino extends ChangeNotifier {
  PerfilVecino(this.cliente) {
    cliente.sesion.addListener(_cambioSesion);
  }
  final Cliente cliente;
  String? _token;
  Perfil? _perfil;
  ErrorApi? error;
  bool cargando = false;
  int _turno = 0;

  Perfil? get perfil => _token == cliente.sesion.token ? _perfil : null;

  void _cambioSesion() {
    if (_token == cliente.sesion.token) return;
    _turno++;
    _token = null;
    _perfil = null;
    error = null;
    cargando = false;
    notifyListeners();
  }

  /// Pide el perfil si aún no lo tiene (o si se fuerza).
  Future<void> cargar({bool forzar = false}) async {
    if (cargando || (!forzar && perfil != null)) return;
    final token = cliente.sesion.token;
    if (token == null) return;
    final turno = ++_turno;
    cargando = true;
    error = null;
    notifyListeners();
    try {
      final datos = Perfil.fromJson(await cliente.pedir('/vecinos/me'));
      if (turno != _turno) return;
      _token = token;
      _perfil = datos;
    } on ErrorApi catch (e) {
      if (turno == _turno) error = e;
    } catch (_) {
      if (turno == _turno) error = errorInesperado;
    } finally {
      if (turno == _turno) {
        cargando = false;
        notifyListeners();
      }
    }
  }

  /// Envía solo lo que cambió (#28) y guarda la respuesta.
  Future<void> guardar(Map<String, Object?> cambios) async {
    final token = cliente.sesion.token;
    final datos = Perfil.fromJson(
      await cliente.pedir('/vecinos/me', metodo: 'PATCH', cuerpo: cambios),
    );
    if (token != cliente.sesion.token) return;
    _turno++;
    _token = token;
    _perfil = datos;
    error = null;
    cargando = false;
    notifyListeners();
  }

  Future<Metricas> metricas() async =>
      Metricas.fromJson(await cliente.pedir('/vecinos/me/metricas'));

  @override
  void dispose() {
    cliente.sesion.removeListener(_cambioSesion);
    super.dispose();
  }
}
