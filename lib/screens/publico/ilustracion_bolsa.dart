import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema.dart';

/// Dibujo decorativo de la portada: una bolsa de papel con alimentos y una
/// etiqueta. Al abrir la página los alimentos asoman desde la bolsa y la
/// etiqueta se mece, igual que en la web anterior. Sin animación si el
/// sistema pide reducir el movimiento.
class IlustracionBolsa extends StatefulWidget {
  const IlustracionBolsa({super.key});
  @override
  State<IlustracionBolsa> createState() => _IlustracionBolsaState();
}

class _IlustracionBolsaState extends State<IlustracionBolsa>
    with SingleTickerProviderStateMixin {
  // Avance de 0 a 1. Cada cuadro suma como máximo 32 ms: si el navegador se
  // traba mientras carga la web, la animación no se salta ninguna parte.
  final _avance = ValueNotifier<double>(0);
  late final _reloj = createTicker(_avanzar);
  Duration _anterior = Duration.zero;
  static const _duracion = Duration(milliseconds: 1600);
  static const _maximoPorCuadro = Duration(milliseconds: 32);

  void _avanzar(Duration transcurrido) {
    var paso = transcurrido - _anterior;
    _anterior = transcurrido;
    if (paso > _maximoPorCuadro) paso = _maximoPorCuadro;
    _avance.value =
        (_avance.value + paso.inMicroseconds / _duracion.inMicroseconds).clamp(
          0.0,
          1.0,
        );
    if (_avance.value == 1) _reloj.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _reloj.stop();
      _avance.value = 1;
    } else if (_avance.value == 0 && !_reloj.isActive) {
      _reloj.start();
    }
  }

  @override
  void dispose() {
    _reloj.dispose();
    _avance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: AspectRatio(
          aspectRatio: 440 / 460,
          child: CustomPaint(painter: _Dibujo(_avance)),
        ),
      ),
    ),
  );
}

/// Mismas formas y tiempos que IlustracionBolsa.vue (lienzo de 440 × 460).
class _Dibujo extends CustomPainter {
  _Dibujo(this.tiempo) : super(repaint: tiempo);
  final ValueListenable<double> tiempo;

  static const _duracion = 1.6; // segundos de toda la animación
  static const _asomar = 0.7; // segundos que tardan los alimentos en subir

  /// Alimentos: suben 70 px hasta su lugar.
  double get _subida {
    final t = (tiempo.value * _duracion / _asomar).clamp(0.0, 1.0);
    return 70 * (1 - Curves.easeOut.transform(t));
  }

  /// Etiqueta: 9° → −5° (40 %) → 2° (70 %) → 0°.
  double get _giro {
    const pasos = [(0.0, 9.0), (0.4, -5.0), (0.7, 2.0), (1.0, 0.0)];
    final t = tiempo.value;
    for (var i = 1; i < pasos.length; i++) {
      final (fin, hasta) = pasos[i];
      final (inicio, desde) = pasos[i - 1];
      if (t <= fin) {
        final avance = Curves.easeOut.transform((t - inicio) / (fin - inicio));
        return (desde + (hasta - desde) * avance) * math.pi / 180;
      }
    }
    return 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 440, size.height / 460);
    Paint relleno(int color, [double opacidad = 1]) =>
        Paint()..color = Color(color).withValues(alpha: opacidad);
    Paint trazo(int color, double ancho) => Paint()
      ..color = Color(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = ancho
      ..strokeCap = StrokeCap.round;
    void girado(double grados, Offset centro, void Function() dibujar) {
      canvas
        ..save()
        ..translate(centro.dx, centro.dy)
        ..rotate(grados * math.pi / 180)
        ..translate(-centro.dx, -centro.dy);
      dibujar();
      canvas.restore();
    }

    // Fondo y sombra.
    canvas.drawCircle(const Offset(220, 232), 200, relleno(0xffdcefe3));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(220, 420), width: 272, height: 26),
      relleno(0xff012d1d, .14),
    );

    // Alimentos, detrás del borde de la bolsa.
    canvas
      ..save()
      ..translate(0, _subida);
    girado(14, const Offset(265, 147), () {
      canvas.drawRRect(
        RRect.fromLTRBR(243, 62, 287, 232, const Radius.circular(22)),
        relleno(0xffd9954a),
      );
    });
    final cortes = trazo(0xff8a5a1b, 5);
    canvas
      ..drawLine(const Offset(270, 98), const Offset(292, 111), cortes)
      ..drawLine(const Offset(261, 130), const Offset(283, 143), cortes)
      ..drawLine(const Offset(253, 162), const Offset(275, 175), cortes);
    void hoja(double x, double y, double rx, double ry, double grados, int c) =>
        girado(grados, Offset(x, y), () {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(x, y),
              width: rx * 2,
              height: ry * 2,
            ),
            relleno(c),
          );
        });
    hoja(162, 128, 20, 56, -16, 0xff2f7d55);
    hoja(197, 112, 20, 60, 0, 0xff2f7d55);
    hoja(136, 156, 17, 46, -34, 0xff409a6c);
    canvas.drawCircle(const Offset(222, 174), 36, relleno(0xffd2493a));
    canvas.drawPath(
      Path()
        ..moveTo(222, 141)
        ..quadraticBezierTo(222, 126, 234, 122),
      trazo(0xff1b4332, 5),
    );
    canvas.restore();

    // Bolsa y su borde en zigzag.
    canvas.drawPath(
      Path()
        ..moveTo(100, 178)
        ..lineTo(340, 178)
        ..lineTo(324, 418)
        ..lineTo(116, 418)
        ..close(),
      relleno(0xffe2bd8a),
    );
    final borde = Path()
      ..moveTo(100, 178)
      ..relativeLineTo(16, -12);
    for (var i = 0; i < 12; i++) {
      borde.relativeLineTo(17, i.isEven ? 12 : -12);
    }
    borde
      ..relativeLineTo(20, 12)
      ..lineTo(340, 200)
      ..lineTo(100, 200)
      ..close();
    canvas.drawPath(borde, relleno(0xffeccb9d));
    canvas.drawPath(
      Path()
        ..moveTo(340, 200)
        ..lineTo(310, 418)
        ..lineTo(324, 418)
        ..close(),
      relleno(0xffb98b50, .45),
    );

    // Etiqueta que cuelga de la bolsa y se mece.
    canvas
      ..save()
      ..translate(220, 200)
      ..rotate(_giro)
      ..translate(-220, -200)
      ..drawLine(
        const Offset(220, 200),
        const Offset(220, 246),
        Paint()
          ..color = verdeOscuro
          ..strokeWidth = 3,
      )
      ..drawRRect(
        RRect.fromLTRBR(158, 246, 282, 362, const Radius.circular(16)),
        relleno(0xff012d1d),
      )
      ..drawCircle(const Offset(220, 262), 6, relleno(0xfffbf9f4));
    for (final (palabra, linea) in [('Bolsa', 304.0), ('sorpresa', 334.0)]) {
      final texto = TextPainter(
        text: TextSpan(
          text: palabra,
          style: letra(titulo: true, tamano: 25, peso: 700, color: naranja),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final base = texto.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      texto
        ..paint(canvas, Offset(220 - texto.width / 2, linea - base))
        ..dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dibujo antes) => antes.tiempo != tiempo;
}
