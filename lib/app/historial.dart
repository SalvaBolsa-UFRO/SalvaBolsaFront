import 'rutas.dart';

/// Pasos que no son destino de Atrás una vez que se avanza desde ellos: el
/// pago ya iniciado y los formularios ya enviados.
const _sinVuelta = {
  '/verificar-correo',
  '/restablecer-password',
  '/vecino/carrito/:id/pago',
  '/vecino/perfil/datos',
  '/vecino/perfil/preferencias',
  '/comercio/bolsas/nueva',
  '/comercio/bolsas/:id/similar',
  '/comercio/productos/nuevo',
  '/comercio/productos/:id/editar',
};

/// Pantallas que visitó la persona en el teléfono, para que Atrás vuelva a
/// la anterior. go_router reemplaza la página en cada cambio, así que la
/// pila del Navigator no sirve para esto.
class HistorialMovil {
  final _pantallas = <String>[];

  /// Anota la pantalla que se está mostrando (dirección con sus filtros).
  void registrar(String ubicacion) {
    final ruta = Uri.parse(ubicacion).path;
    // Una pestaña raíz empieza un recorrido nuevo.
    if (raices.contains(ruta)) {
      _pantallas
        ..clear()
        ..add(ubicacion);
      return;
    }
    final ya = _pantallas.lastIndexWhere((p) => Uri.parse(p).path == ruta);
    if (ya >= 0) {
      // Volvió a una pantalla anterior: se olvida lo que quedó adelante.
      _pantallas
        ..removeRange(ya, _pantallas.length)
        ..add(ubicacion);
      return;
    }
    if (_pantallas.isNotEmpty && _deUnaVez(_pantallas.last)) {
      _pantallas.removeLast();
    }
    _pantallas.add(ubicacion);
  }

  bool _deUnaVez(String ubicacion) {
    final ruta = Uri.parse(ubicacion).path;
    return _sinVuelta.any((p) => coincide(p, ruta));
  }

  /// La pantalla visitada antes de la actual, o null si se llegó directo.
  String? anterior() =>
      _pantallas.length >= 2 ? _pantallas[_pantallas.length - 2] : null;

  void limpiar() => _pantallas.clear();
}

/// Historial de la app en el teléfono.
final historial = HistorialMovil();
