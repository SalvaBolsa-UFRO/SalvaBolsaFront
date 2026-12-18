import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/app/rutas.dart';

void main() {
  test('Atrás lleva a la página padre que existe', () {
    expect(rutaPadre('/vecino/descubrir/abc'), descubrir);
    expect(rutaPadre('/vecino/carrito/k1/pago'), '/vecino/carrito');
    expect(rutaPadre('/vecino/carrito/k1/resultado'), '/vecino/carrito');
    expect(rutaPadre('/vecino/rescates/k1/credencial'), '/vecino/rescates');
    expect(rutaPadre('/vecino/perfil/datos'), '/vecino/perfil');
    expect(
      rutaPadre('/comercio/productos/p1/editar'),
      '/comercio/productos/p1',
    );
    expect(rutaPadre('/comercio/saldo/retiros/r1'), '/comercio/saldo');
    expect(rutaPadre('/comercio/local'), resumen);
    expect(rutaPadre('/vecino/carrito'), descubrir);
    expect(rutaPadre('/entrar'), '/');
    expect(rutaPadre('/registro/vecino'), '/');
  });

  test('en las pestañas raíz Atrás sale de la app', () {
    for (final raiz in [
      '/',
      descubrir,
      '/vecino/rescates',
      '/vecino/perfil',
      resumen,
      '/comercio/bolsas',
      '/comercio/validar',
      '/comercio/saldo',
    ]) {
      expect(rutaPadre(raiz), isNull, reason: raiz);
    }
  });
}
