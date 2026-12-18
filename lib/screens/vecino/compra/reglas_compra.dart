// Reglas de presentación de la compra (RF-20 a RF-22).

import '../../../models/pedido.dart';
import '../../../models/plantilla.dart' show alergenos;
import '../../../services/cliente.dart';

const rutaCarrito = '/vecino/carrito';

String _id(String id) => Uri.encodeComponent(id);
String rutaPago(String pedidoId) => '$rutaCarrito/${_id(pedidoId)}/pago';
String rutaResultado(String pedidoId) =>
    '$rutaCarrito/${_id(pedidoId)}/resultado';
String rutaCredencial(String pedidoId) =>
    '/vecino/rescates/${_id(pedidoId)}/credencial';

/// Anuncio para el lector de pantalla: solo cuando quedan 5 minutos, 1
/// minuto o se acabó el tiempo; no cada segundo.
String? anuncioTiempo(Duration restante) {
  if (restante <= Duration.zero) return 'Se acabó el tiempo para pagar.';
  if (restante <= const Duration(minutes: 1)) {
    return 'Queda menos de 1 minuto para pagar.';
  }
  if (restante <= const Duration(minutes: 5)) {
    return 'Quedan menos de 5 minutos para pagar.';
  }
  return null;
}

/// Texto de un error al agregar, quitar o pagar. Los mensajes del backend
/// para estos casos ya son los de la SRS.
String mensajeCompra(ErrorApi e) => switch (e.codigo) {
  'PASARELA_NO_DISPONIBLE' =>
    'La pasarela de pago no está disponible. Intenta de nuevo en unos '
        'minutos.',
  'RETENCION_VENCIDA' =>
    'Se acabó el tiempo para pagar y las bolsas volvieron a la venta.',
  'SIN_CONEXION' => 'No se pudo conectar. Revisa tu conexión y reintenta.',
  _ => e.mensaje,
};

/// Si conviene reintentar con la misma clave: la solicitud pudo no llegar
/// o la pasarela no respondió.
bool mismaClave(ErrorApi e) =>
    e.estado == 0 || e.codigo == 'PASARELA_NO_DISPONIBLE';

enum ResultadoPago {
  aprobado,
  rechazado,
  esperando,
  vencido,
  reembolsado,
  otro,
}

/// Qué pasó con el pago al volver de la pasarela.
ResultadoPago resultadoPago(Pedido p) => switch (p.estado) {
  'CONFIRMADA' || 'RETIRADA' => ResultadoPago.aprobado,
  'CANCELADA_REEMBOLSADA' => ResultadoPago.reembolsado,
  'ANULADA' => ResultadoPago.vencido,
  'RESERVADA' => switch (p.pago?.estado) {
    'RECHAZADO' => ResultadoPago.rechazado,
    'VENCIDO' => ResultadoPago.vencido,
    _ => ResultadoPago.esperando,
  },
  _ => ResultadoPago.otro,
};

/// Solo se sale a direcciones web.
bool urlSegura(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty;
}

/// "482913" → "4 8 2 9 1 3": el lector lo dice cifra por cifra.
String deletrear(String codigo) => codigo.split('').join(' ');

/// Condición de alérgenos del pago (IU-06). Con los alérgenos de cada
/// bolsa (#26) se nombran; si no se pudieron leer, queda el aviso general.
String textoAlergenos(List<(String, List<String>)>? porBolsa) {
  const consulta = 'Si tienes alergias, consulta al comercio antes de pagar.';
  if (porBolsa == null) {
    return 'Las bolsas pueden contener alérgenos. $consulta';
  }
  String nombres(List<String> lista) => lista.isEmpty
      ? 'sin información del comercio'
      : lista.map((a) => alergenos[a] ?? a).join(', ').toLowerCase();
  final partes = [
    for (final (bolsa, lista) in porBolsa) '$bolsa: ${nombres(lista)}',
  ];
  return 'Alérgenos declarados. ${partes.join('; ')}. $consulta';
}
