import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/compra.dart';
import 'package:salvabolsa/models/pedido.dart';
import 'package:salvabolsa/screens/vecino/compra/reglas_compra.dart';
import 'package:salvabolsa/services/cliente.dart';
import 'package:salvabolsa/services/compra.dart';

import 'apoyo/api_falsa.dart';

Pedido conPago(String estado, [String? pago]) => Pedido.fromJson({
  ...pedidoFalso('x', estado),
  if (pago != null) 'pago': {'estado': pago, 'pagoTardio': false},
});

void main() {
  test('la clave de idempotencia es un UUID v4 distinto cada vez', () {
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(nuevaClave(), matches(uuid));
    expect(nuevaClave(Random(1)), matches(uuid));
    expect(nuevaClave(), isNot(nuevaClave()));
  });

  test('el lector anuncia el tiempo solo a los 5 min, 1 min y al final', () {
    expect(anuncioTiempo(const Duration(minutes: 9)), isNull);
    expect(anuncioTiempo(const Duration(minutes: 5, seconds: 1)), isNull);
    expect(
      anuncioTiempo(const Duration(minutes: 5)),
      'Quedan menos de 5 minutos para pagar.',
    );
    expect(
      anuncioTiempo(const Duration(seconds: 59)),
      'Queda menos de 1 minuto para pagar.',
    );
    expect(anuncioTiempo(Duration.zero), 'Se acabó el tiempo para pagar.');
  });

  test('resultado del pago según el pedido', () {
    expect(resultadoPago(conPago('CONFIRMADA')), ResultadoPago.aprobado);
    expect(
      resultadoPago(conPago('RESERVADA', 'RECHAZADO')),
      ResultadoPago.rechazado,
    );
    expect(
      resultadoPago(conPago('RESERVADA', 'PENDIENTE')),
      ResultadoPago.esperando,
    );
    expect(resultadoPago(conPago('RESERVADA')), ResultadoPago.esperando);
    expect(
      resultadoPago(conPago('RESERVADA', 'VENCIDO')),
      ResultadoPago.vencido,
    );
    expect(resultadoPago(conPago('ANULADA')), ResultadoPago.vencido);
    expect(
      resultadoPago(conPago('CANCELADA_REEMBOLSADA')),
      ResultadoPago.reembolsado,
    );
    expect(resultadoPago(conPago('EXPIRADA_NO_SHOW')), ResultadoPago.otro);
  });

  test('solo se sale a la pasarela por http o https', () {
    expect(urlSegura('https://pasarela.example/checkout/ps_1'), isTrue);
    expect(urlSegura('http://127.0.0.1:8099/checkout/ps_1'), isTrue);
    expect(urlSegura('javascript:alert(1)'), isFalse);
    expect(urlSegura('/vecino/rescates'), isFalse);
    expect(urlSegura('https://'), isFalse);
  });

  test('mensajes y reintentos de la compra', () {
    const caida = ErrorApi(503, 'PASARELA_NO_DISPONIBLE', 'Reintenta.');
    expect(mensajeCompra(caida), contains('pasarela de pago no está'));
    expect(mismaClave(caida), isTrue);
    expect(mismaClave(const ErrorApi(0, 'SIN_CONEXION', '')), isTrue);
    const agotada = ErrorApi(409, 'STOCK_AGOTADO', 'Esta bolsa ya no está');
    expect(mensajeCompra(agotada), 'Esta bolsa ya no está');
    expect(mismaClave(agotada), isFalse);
    expect(deletrear('482913'), '4 8 2 9 1 3');
  });

  test('rutas de la compra', () {
    expect(rutaPago('a b'), '/vecino/carrito/a%20b/pago');
    expect(rutaResultado('k1'), '/vecino/carrito/k1/resultado');
    expect(rutaCredencial('k1'), '/vecino/rescates/k1/credencial');
  });

  test('lee el carrito, el pago y la credencial del contrato', () {
    final p = pedidoFalso('k1', 'RESERVADA', precios: [2990, 3500]);
    final c = Carrito.fromJson({
      'pedidos': [p],
      'bolsasRetenidas': 2,
      'maxBolsasRetenidas': 3,
      'total': 6490,
      'horaServidor': '2026-09-24T18:05:00-03:00',
    });
    expect(c.pedidos.single.items.first.valorMinimoGarantizado, 9500);
    expect(c.pedidos.single.corteCierre, DateTime.utc(2026, 9, 25));
    expect(c.horaServidor, DateTime.utc(2026, 9, 24, 21, 5));
    final cr = Credencial.fromJson(
      credencialFalsa(pedidoFalso('k2', 'CONFIRMADA'), venceAntes: true),
    );
    expect(cr.codigoRespaldo, '482913');
    expect(cr.venceAntesDelLimiteRetiro, isTrue);
    expect(cr.limiteRetiro, DateTime.utc(2026, 9, 24, 23, 30));
  });
}
