import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../app/tema.dart';

/// Isotipo oficial que va al centro del QR (512 px, nítido a pantalla
/// completa en pantallas de alta densidad).
const logoQr = AssetImage('assets/imagenes/marca_qr.png');

/// Matriz del QR con corrección H (30 %): la necesaria para tapar el centro
/// con el logo sin perder lectura.
QrImage matrizQr(String datos) => QrImage(
  QrCode(
    payload: QrPayload.fromString(datos),
    errorCorrectLevel: QrErrorCorrectLevel.high,
  ),
);

/// Centros de los patrones de alineación de una versión de QR (ISO/IEC
/// 18004, anexo E).
List<int> centrosAlineacion(int version) {
  if (version == 1) return const [];
  final cantidad = version ~/ 7 + 2;
  final paso = version == 32
      ? 26
      : (version * 4 + cantidad * 2 + 1) ~/ (cantidad * 2 - 2) * 2;
  final ultimo = version * 4 + 10;
  return [6, for (var i = cantidad - 2; i >= 0; i--) ultimo - i * paso];
}

/// Lado, en módulos, del recuadro blanco del logo, centrado en la grilla:
/// el mayor número impar que no pasa del 22 % del lado del símbolo y no
/// tapa ningún patrón de alineación, sin bajar del 16 %. Es 0 (QR sin logo)
/// si no cabe, como en las versiones con un patrón justo al centro.
int ladoCajaLogo(QrImage matriz) {
  final n = matriz.moduleCount;
  final centros = centrosAlineacion(matriz.typeNumber);
  var lado = (n * .22).floor();
  if (lado.isEven) lado--;
  for (; lado >= n * .16; lado -= 2) {
    final desde = (n - lado) ~/ 2, hasta = desde + lado - 1;
    // Cada patrón ocupa su centro ± 2 módulos.
    if (!centros.any((c) => c + 2 >= desde && c - 2 <= hasta)) return lado;
  }
  return 0;
}

/// QR con el logo de SalvaBolsa al centro. La misma pieza sirve para la
/// tarjeta y para la vista a pantalla completa. El logo se carga una sola
/// vez: al renovarse la credencial solo cambia la matriz. Si el logo no
/// carga, se dibuja el QR completo, sin recuadro.
class QrMarca extends StatefulWidget {
  const QrMarca(this.datos, {super.key, this.logo = logoQr});
  final String datos;
  final ImageProvider logo;
  @override
  State<QrMarca> createState() => _QrMarcaState();
}

class _QrMarcaState extends State<QrMarca> {
  late QrImage matriz = matrizQr(widget.datos);
  ui.Image? logo;
  ImageStream? flujo;
  late final oyente = ImageStreamListener(
    (info, _) {
      if (!mounted) return;
      setState(() {
        logo?.dispose();
        logo = info.image.clone();
      });
      info.dispose();
    },
    // Sin logo, el QR sigue completo y válido.
    onError: (_, _) {},
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    cargarLogo();
  }

  @override
  void didUpdateWidget(QrMarca anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.datos != widget.datos) matriz = matrizQr(widget.datos);
    if (anterior.logo != widget.logo) cargarLogo();
  }

  void cargarLogo() {
    final nuevo = widget.logo.resolve(createLocalImageConfiguration(context));
    if (nuevo.key == flujo?.key) return;
    flujo?.removeListener(oyente);
    flujo = nuevo..addListener(oyente);
  }

  @override
  void dispose() {
    flujo?.removeListener(oyente);
    logo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: PintorQr(matriz, logo: logo));
}

/// Dibuja el QR con el estilo de SalvaBolsa: módulos en puntos verde
/// oscuro, ojos rectos de dos verdes y el isotipo al centro, sobre un
/// recuadro blanco con los módulos excavados y un aro naranja. Mantiene el
/// margen blanco de 4 módulos y el contraste alto.
///
/// Los ojos y los patrones de alineación van rectos a propósito: con
/// esquinas redondeadas, los lectores que buscan cuadriláteros dejan de
/// encontrar este QR, que por la longitud del token es muy denso.
class PintorQr extends CustomPainter {
  PintorQr(this.matriz, {this.logo});
  final QrImage matriz;
  final ui.Image? logo;

  /// Diámetro de cada punto, en módulos: deja ver el patrón sin perder
  /// tinta suficiente para la cámara.
  static const punto = .9;

  @override
  void paint(Canvas canvas, Size size) {
    final n = matriz.moduleCount;
    final m = size.shortestSide / (n + 8);
    final caja = logo == null ? 0 : ladoCajaLogo(matriz);
    final desde = (n - caja) ~/ 2, hasta = desde + caja;
    bool enCaja(int f, int c) =>
        f >= desde && f < hasta && c >= desde && c < hasta;

    // Ojos (7×7) y patrones de alineación (5×5) se dibujan aparte.
    final ojos = [(0, 0), (0, n - 7), (n - 7, 0)];
    final centros = centrosAlineacion(matriz.typeNumber);
    final alineacion = [
      for (final f in centros)
        for (final c in centros)
          if (!ojos.any(
            (o) => (f - o.$1 - 3).abs() <= 5 && (c - o.$2 - 3).abs() <= 5,
          ))
            (f, c),
    ];
    bool enPatron(int f, int c) =>
        ojos.any(
          (o) => f >= o.$1 && f < o.$1 + 7 && c >= o.$2 && c < o.$2 + 7,
        ) ||
        alineacion.any((a) => (f - a.$1).abs() <= 2 && (c - a.$2).abs() <= 2);

    Rect celdas(int f, int c, int lado) =>
        Rect.fromLTWH((c + 4) * m, (f + 4) * m, lado * m, lado * m);
    final tinta = Paint()..color = verdeOscuro;

    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (var f = 0; f < n; f++) {
      for (var c = 0; c < n; c++) {
        if (!matriz.isDark(f, c) || enCaja(f, c) || enPatron(f, c)) continue;
        canvas.drawCircle(
          Offset((c + 4.5) * m, (f + 4.5) * m),
          m * punto / 2,
          tinta,
        );
      }
    }

    // Marco de un módulo de grosor y centro sólido de 3×3 (o 1×1).
    void patron(Rect r, Color centro) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(r)
          ..addRect(r.deflate(m)),
        tinta,
      );
      canvas.drawRect(r.deflate(2 * m), Paint()..color = centro);
    }

    for (final (f, c) in ojos) {
      patron(celdas(f, c, 7), verde);
    }
    for (final (f, c) in alineacion) {
      patron(celdas(f - 2, c - 2, 5), verdeOscuro);
    }

    final imagen = logo;
    if (imagen == null || caja == 0) return;
    final recuadro = celdas(desde, desde, caja);
    canvas.drawRRect(
      RRect.fromRectAndRadius(recuadro, Radius.circular(2 * m)),
      Paint()..color = const Color(0xffffffff),
    );
    // Aro naranja de la marca, dentro del recuadro excavado.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        recuadro.deflate(.5 * m),
        Radius.circular(1.6 * m),
      ),
      Paint()
        ..color = naranja
        ..style = PaintingStyle.stroke
        ..strokeWidth = .35 * m,
    );
    canvas.drawImageRect(
      imagen,
      Offset.zero & Size(imagen.width.toDouble(), imagen.height.toDouble()),
      recuadro.deflate(1.4 * m),
      Paint()
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(PintorQr anterior) =>
      anterior.matriz != matriz || anterior.logo != logo;
}
