// Reglas de presentación de Mis rescates (RF-23).

import '../../../models/pedido.dart';
import '../../../services/formato.dart';

const rutaRescates = '/vecino/rescates';

class Filtros {
  const Filtros(this.grupo, {this.estado, this.pagina = 1});
  final GrupoPedidos grupo;
  final String? estado;
  final int pagina;

  @override
  bool operator ==(Object other) =>
      other is Filtros &&
      other.grupo == grupo &&
      other.estado == estado &&
      other.pagina == pagina;
  @override
  int get hashCode => Object.hash(grupo, estado, pagina);
  @override
  String toString() => 'Filtros($grupo, $estado, $pagina)';
}

/// Los filtros van en la dirección. Un valor que no existe, o que se
/// repite, se ignora.
Filtros leerFiltros(Map<String, List<String>> consulta) {
  String? unico(String clave) {
    final valores = consulta[clave];
    return valores != null && valores.length == 1 ? valores.single : null;
  }

  final grupo = unico('ver') == 'historial'
      ? GrupoPedidos.historial
      : GrupoPedidos.activos;
  final pagina = unico('pagina');
  final estado = unico('estado');
  return Filtros(
    grupo,
    estado:
        grupo == GrupoPedidos.historial && estadosHistorial.containsKey(estado)
        ? estado
        : null,
    pagina: pagina != null && RegExp(r'^[1-9]\d{0,5}$').hasMatch(pagina)
        ? int.parse(pagina)
        : 1,
  );
}

/// Lo contrario de leerFiltros. Omite los valores por defecto.
Map<String, String> escribirFiltros(Filtros f) => {
  if (f.grupo == GrupoPedidos.historial) 'ver': 'historial',
  'estado': ?f.estado,
  if (f.pagina > 1) 'pagina': '${f.pagina}',
};

/// Dirección de Mis rescates con esos filtros.
String direccionRescates(Filtros f) {
  final consulta = escribirFiltros(f);
  return consulta.isEmpty
      ? rutaRescates
      : Uri(path: rutaRescates, queryParameters: consulta).toString();
}

/// Tiempo → "09:05". Nunca baja de "00:00".
String tiempoRestante(Duration restante) {
  final ms = restante.inMilliseconds;
  final segundos = ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(segundos ~/ 60)}:${dos(segundos % 60)}';
}

/// Qué significa el total según el estado. Un pedido anulado no se cobró.
String textoTotal(String estado) => switch (estado) {
  'RESERVADA' => 'Por pagar',
  'ANULADA' => 'Sin cobro',
  _ => 'Pagado',
};

const _porcentajes = {
  'NO_RETIRO_30': ' (30 %)',
  'PAGO_TARDIO_100': ' (100 %)',
  'COBRO_DUPLICADO_100': ' (100 %)',
};

String tituloReembolso(String motivo) =>
    'Reembolso${_porcentajes[motivo] ?? ''}';

String estadoReembolso(String estado, DateTime? completadoEn) =>
    switch (estado) {
      'COMPLETADO' =>
        completadoEn == null
            ? 'Devuelto'
            : 'Devuelto el ${diaMes(completadoEn)}',
      'FALLIDO' => 'No se pudo devolver',
      _ => 'Devolución en proceso',
    };

/// Título del estado vacío.
String textoVacio(Filtros f, int totalItems) {
  if (totalItems > 0) return 'No hay pedidos en esta página';
  if (f.estado != null) return 'No tienes pedidos con este estado';
  return f.grupo == GrupoPedidos.activos
      ? 'No tienes pedidos activos'
      : 'Tu historial está vacío';
}
