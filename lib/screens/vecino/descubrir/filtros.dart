import 'package:flutter/foundation.dart';

import '../../../models/plantilla.dart' as plantilla;
import '../../../models/bolsa_cercana.dart';
import '../../../models/vecino.dart';

/// Largo máximo de la búsqueda, como en el backend.
const largoBusqueda = 60;

/// FiltrosDescubrir de Descubrir. Viven en la dirección: se conservan al recargar
/// o al volver atrás. La ubicación, no.
@immutable
class FiltrosDescubrir {
  const FiltrosDescubrir({
    this.texto = '',
    this.categorias = const [],
    this.comuna,
    this.pagina = 1,
  });
  final String texto;
  final List<String> categorias;
  final String? comuna;
  final int pagina;

  /// Lee la consulta de la dirección. Un valor que no existe se ignora.
  factory FiltrosDescubrir.leer(Map<String, List<String>> consulta) {
    String? uno(String clave) {
      final valores = consulta[clave];
      return valores != null && valores.length == 1 ? valores.first : null;
    }

    final q = uno('q')?.trim() ?? '';
    final comuna = uno('comuna');
    final pagina = uno('pagina');
    final pedidas = consulta['categorias'] ?? const [];
    return FiltrosDescubrir(
      texto: String.fromCharCodes(q.runes.take(largoBusqueda)).trim(),
      categorias: [
        for (final c in plantilla.categorias.keys)
          if (pedidas.contains(c)) c,
      ],
      comuna: comunas.containsKey(comuna) ? comuna : null,
      pagina: pagina != null && RegExp(r'^[1-9]\d{0,5}$').hasMatch(pagina)
          ? int.parse(pagina)
          : 1,
    );
  }

  /// Lo contrario de leer. Omite los valores por defecto.
  Map<String, Object> escribir() => {
    if (texto.isNotEmpty) 'q': texto,
    if (categorias.isNotEmpty) 'categorias': categorias,
    'comuna': ?comuna,
    if (pagina > 1) 'pagina': '$pagina',
  };

  /// Copia con cambios. Cualquier cambio vuelve a la primera página.
  FiltrosDescubrir cambiar({
    String? texto,
    List<String>? categorias,
    String? Function()? comuna,
    int pagina = 1,
  }) => FiltrosDescubrir(
    texto: texto ?? this.texto,
    categorias: categorias ?? this.categorias,
    comuna: comuna == null ? this.comuna : comuna(),
    pagina: pagina,
  );

  bool get hayFiltros => texto.isNotEmpty || categorias.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is FiltrosDescubrir &&
      other.texto == texto &&
      listEquals(other.categorias, categorias) &&
      other.comuna == comuna &&
      other.pagina == pagina;

  @override
  int get hashCode =>
      Object.hash(texto, Object.hashAll(categorias), comuna, pagina);
}

String quedan(int disponibles) =>
    disponibles == 1 ? 'Queda 1 bolsa' : 'Quedan $disponibles bolsas';

String cuantasOfertas(int total) => total == 1 ? '1 oferta' : '$total ofertas';

/// Tiempo hasta que termina el próximo horario de retiro, medido con la
/// hora del servidor. El mínimo de 5 s evita pedir la lista sin parar si
/// una bolsa vencida sigue llegando.
Duration? proximoCierre(PaginaCercanas pagina) {
  final ahora = pagina.horaServidor;
  if (pagina.items.isEmpty || ahora == null) return null;
  final primero = pagina.items
      .map((b) => b.ventana.fin)
      .reduce((a, b) => a.isBefore(b) ? a : b);
  final falta = primero.difference(ahora);
  const minimo = Duration(seconds: 5);
  return falta < minimo ? minimo : falta;
}
