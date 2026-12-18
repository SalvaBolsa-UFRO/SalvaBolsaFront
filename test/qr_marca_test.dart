import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';
import 'package:salvabolsa/widgets/qr_marca.dart';

/// Token ficticio con la forma del que firma el backend (JWS ES256 con
/// pid, cid, jti, iat y exp): misma longitud, ningún dato real.
String tokenFicticio([int semilla = 0]) {
  String b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
  String uuid(int n) =>
      '${n.toRadixString(16).padLeft(8, '0')}-0000-4000-8000-000000000000';
  final cabecera = utf8.encode('{"alg":"ES256","kid":"sb-qr-1","typ":"JWT"}');
  final cuerpo = utf8.encode(
    jsonEncode({
      'pid': uuid(semilla + 1),
      'cid': uuid(semilla + 2),
      'jti': uuid(semilla + 3),
      'iat': 1766000000,
      'exp': 1766003600,
    }),
  );
  final firma = List.generate(64, (i) => (i * 37 + semilla) % 256);
  return '${b64(cabecera)}.${b64(cuerpo)}.${b64(firma)}';
}

QrImage conVersion(int version) => QrImage(
  QrCode(
    payload: QrPayload.fromString('x'),
    errorCorrectLevel: QrErrorCorrectLevel.high,
    minTypeNumber: version,
  ),
);

PintorQr pintor(WidgetTester t) =>
    t
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(QrMarca),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as PintorQr;

Widget enCaja(String datos, {ImageProvider logo = logoQr}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: SizedBox.square(dimension: 300, child: QrMarca(datos, logo: logo)),
  ),
);

/// Da tiempo real a que se lea y decodifique el logo.
Future<void> esperarLogo(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await t.pump();
}

void main() {
  test('el token típico mide lo mismo que uno real y usa H, versión 20', () {
    final token = tokenFicticio();
    expect(token.length, 373);
    final m = matrizQr(token);
    expect(m.errorCorrectLevel, QrErrorCorrectLevel.high);
    expect(m.typeNumber, 20);
    expect(m.moduleCount, 97);
    // El token típico lleva el logo grande: 21 de 97 módulos (21,6 %).
    expect(ladoCajaLogo(m), 21);
  });

  test('los patrones de alineación coinciden con la norma', () {
    expect(centrosAlineacion(1), isEmpty);
    expect(centrosAlineacion(7), [6, 22, 38]);
    expect(centrosAlineacion(14), [6, 26, 46, 66]);
    expect(centrosAlineacion(20), [6, 34, 62, 90]);
    expect(centrosAlineacion(21), [6, 28, 50, 72, 94]);
    expect(centrosAlineacion(32), [6, 34, 60, 86, 112, 138]);
    expect(centrosAlineacion(40), [6, 30, 58, 86, 114, 142, 170]);
  });

  test('de la versión 14 a la 20 el logo mide 16-22 % y no tapa '
      'patrones de alineación', () {
    for (var v = 14; v <= 20; v++) {
      final m = conVersion(v);
      final lado = ladoCajaLogo(m);
      expect(lado / m.moduleCount, inInclusiveRange(.16, .22), reason: 'v$v');
      final desde = (m.moduleCount - lado) ~/ 2, hasta = desde + lado - 1;
      for (final c in centrosAlineacion(v)) {
        expect(c + 2 < desde || c - 2 > hasta, isTrue, reason: 'v$v, $c');
      }
    }
  });

  test('con un patrón de alineación al centro el QR va sin logo', () {
    for (final v in [7, 10, 13, 21, 27]) {
      expect(ladoCajaLogo(conVersion(v)), 0, reason: 'v$v');
    }
  });

  testWidgets('carga el logo y lo mantiene al renovarse la credencial', (
    t,
  ) async {
    await t.pumpWidget(enCaja(tokenFicticio(1)));
    await esperarLogo(t);
    final antes = pintor(t);
    expect(antes.logo, isNotNull);
    expect(antes.matriz.errorCorrectLevel, QrErrorCorrectLevel.high);

    await t.pumpWidget(enCaja(tokenFicticio(2)));
    final despues = pintor(t);
    expect(despues.matriz, isNot(same(antes.matriz)));
    // Sin cuadro vacío ni parpadeo: el logo sigue cargado desde el primer
    // cuadro de la credencial nueva.
    expect(despues.logo, same(antes.logo));
    expect(despues.shouldRepaint(antes), isTrue);
  });

  testWidgets('si el logo no carga, el QR se dibuja completo', (t) async {
    await t.pumpWidget(
      enCaja(
        tokenFicticio(),
        logo: const AssetImage('assets/imagenes/no_existe.png'),
      ),
    );
    await esperarLogo(t);
    expect(t.takeException(), isNull);
    expect(pintor(t).logo, isNull);
    expect(pintor(t).matriz.errorCorrectLevel, QrErrorCorrectLevel.high);
  });

  testWidgets('excava el centro, deja blanco el borde y pinta el aro naranja', (
    t,
  ) async {
    await t.pumpWidget(enCaja(tokenFicticio()));
    await esperarLogo(t);
    final p = pintor(t);
    // 5 px por módulo: 97 módulos + 8 de margen.
    const lado = 525;
    final datos = (await t.runAsync(() async {
      final grabadora = ui.PictureRecorder();
      p.paint(Canvas(grabadora), Size.square(lado.toDouble()));
      final imagen = await grabadora.endRecording().toImage(lado, lado);
      return imagen.toByteData();
    }))!;
    bool blanco(int x, int y) {
      final i = (y * lado + x) * 4;
      return datos.getUint8(i) == 255 &&
          datos.getUint8(i + 1) == 255 &&
          datos.getUint8(i + 2) == 255;
    }

    // Recuadro de 21 módulos que empieza en el módulo 38 (+4 de margen): su
    // borde queda blanco y, medio módulo adentro, está el aro naranja.
    const inicio = (38 + 4) * 5, fin = (38 + 21 + 4) * 5;
    for (var x = inicio + 12; x < fin - 12; x += 2) {
      expect(blanco(x, inicio), isTrue, reason: 'borde superior $x');
      expect(blanco(x, fin - 1), isTrue, reason: 'borde inferior $x');
    }
    final aro = ((inicio + 2) * lado + lado ~/ 2) * 4;
    expect(
      [datos.getUint8(aro), datos.getUint8(aro + 1), datos.getUint8(aro + 2)],
      [0xff, 0xb7, 0x4d],
    );
    // La quiet zone de 4 módulos sigue blanca.
    for (var x = 0; x < lado; x += 7) {
      expect(blanco(x, 10), isTrue);
    }
    // Y el logo está pintado: el centro no es blanco.
    expect(blanco(lado ~/ 2, lado ~/ 2), isFalse);
  });
}
