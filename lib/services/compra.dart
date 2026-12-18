import 'dart:math';

import '../models/compra.dart';
import '../models/pedido.dart';
import 'cliente.dart';

/// Clave de idempotencia (UUID v4): si la red falla y se reintenta con la
/// misma clave, el backend no retiene ni cobra dos veces.
String nuevaClave([Random? azar]) {
  final r = azar ?? Random.secure();
  final b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

String _id(String id) => Uri.encodeComponent(id);

/// Carrito, pago y credencial del vecino (RF-20 a RF-22).
extension Compra on Cliente {
  Future<Carrito> obtenerCarrito() async =>
      Carrito.fromJson(await pedir('/vecinos/me/carrito'));

  /// Retiene una bolsa de la publicación por 10 minutos como máximo.
  Future<Carrito> agregarAlCarrito(String publicacionId, String clave) async =>
      Carrito.fromJson(
        await pedir(
          '/vecinos/me/carrito/items',
          metodo: 'POST',
          cuerpo: {'publicacionId': publicacionId, 'cantidad': 1},
          cabeceras: {'X-Idempotency-Key': clave},
        ),
      );

  Future<Carrito> quitarDelCarrito(String itemId) async => Carrito.fromJson(
    await pedir('/vecinos/me/carrito/items/${_id(itemId)}', metodo: 'DELETE'),
  );

  Future<void> vaciarCarrito() =>
      pedir('/vecinos/me/carrito', metodo: 'DELETE');

  /// Crea la sesión de pago. Todas las condiciones van aceptadas: la
  /// pantalla no deja pagar sin marcarlas (RNF-40).
  Future<SesionPago> iniciarPago(
    String pedidoId,
    String clave,
    String urlRetorno,
  ) async => SesionPago.fromJson(
    await pedir(
      '/vecinos/me/pedidos/${_id(pedidoId)}/pago',
      metodo: 'POST',
      cuerpo: {
        'aceptaciones': {for (final c in condicionesCompra) c: true},
        'urlRetorno': urlRetorno,
      },
      cabeceras: {'X-Idempotency-Key': clave},
    ),
  );

  Future<Pedido> obtenerPedido(String pedidoId) async =>
      Pedido.fromJson(await pedir('/vecinos/me/pedidos/${_id(pedidoId)}'));

  Future<Credencial> obtenerCredencial(String pedidoId) async =>
      Credencial.fromJson(
        await pedir('/vecinos/me/pedidos/${_id(pedidoId)}/credencial'),
      );
}

/// Condiciones que el vecino acepta antes de pagar, con el nombre del
/// contrato (AceptacionesPreCompra).
const condicionesCompra = [
  'precioTotal',
  'valorMinimo',
  'alergenos',
  'contenidoSorpresa',
  'ventanaYLimiteRetiro',
  'reglaNoRetiro7030',
  'sinCancelacionPostPago',
];
