import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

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

/// Lado, en módulos, del recuadro blanco del logo: el mayor número impar
/// que no pasa del 18 % del lado del símbolo, centrado en la grilla. Es 0
/// (QR sin logo) si el recuadro taparía un patrón de alineación, como pasa
/// en las versiones que tienen uno justo al centro.
int ladoCajaLogo(QrImage matriz) {
  final n = matriz.moduleCount;
  var lado = (n * .18).floor();
  if (lado.isEven) lado--;
  final desde = (n - lado) ~/ 2, hasta = desde + lado - 1;
  // Cada patrón ocupa su centro ± 2 módulos.
  final choca = centrosAlineacion(matriz.typeNumber)
      .any((c) => c + 2 >= desde && c - 2 <= hasta);
  return choca ? 0 : lado;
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

/// Dibuja el QR con un margen blanco de 4 módulos, como pide la norma. Con
/// logo, no dibuja los módulos bajo el recuadro blanco central (excavación)
/// y pone el isotipo dentro, con un módulo de margen.
class PintorQr extends CustomPainter {
  PintorQr(this.matriz, {this.logo});
  final QrImage matriz;
  final ui.Image? logo;

  @override
  void paint(Canvas canvas, Size size) {
    final n = matriz.moduleCount;
    final modulo = size.shortestSide / (n + 8);
    final caja = logo == null ? 0 : ladoCajaLogo(matriz);
    final desde = (n - caja) ~/ 2, hasta = desde + caja;
    bool tapado(int i) => i >= desde && i < hasta;

    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final tinta = Paint()..color = Colors.black;
    for (var fila = 0; fila < n; fila++) {
      for (var col = 0; col < n; col++) {
        if (tapado(fila) && tapado(col)) continue;
        if (matriz.isDark(fila, col)) {
          canvas.drawRect(
            Rect.fromLTWH(
              (col + 4) * modulo,
              (fila + 4) * modulo,
              modulo + .5,
              modulo + .5,
            ),
            tinta,
          );
        }
      }
    }

    final imagen = logo;
    if (imagen == null || caja == 0) return;
    final recuadro = Rect.fromLTWH(
      (desde + 4) * modulo,
      (desde + 4) * modulo,
      caja * modulo,
      caja * modulo,
    );
    // Cubre también el medio píxel que los módulos vecinos dibujan de más.
    canvas.drawRect(recuadro, Paint()..color = const Color(0xffffffff));
    canvas.drawImageRect(
      imagen,
      Offset.zero & Size(imagen.width.toDouble(), imagen.height.toDouble()),
      recuadro.deflate(modulo),
      Paint()
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(PintorQr anterior) =>
      anterior.matriz != matriz || anterior.logo != logo;
}
