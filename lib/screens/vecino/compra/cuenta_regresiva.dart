import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/compra.dart';
import '../../../widgets/iconos.dart';
import '../rescates/reglas_rescates.dart';
import 'reglas_compra.dart';

/// Tiempo para pagar, medido con la hora del servidor (IU-05): [desfase]
/// es la diferencia entre el servidor y este equipo. Muestra mm:ss y, si
/// se indica, las bolsas retenidas sobre el máximo.
class Retencion extends StatefulWidget {
  const Retencion({
    super.key,
    required this.hasta,
    this.desfase = Duration.zero,
    this.retenidas,
    this.maximo,
    this.alTerminar,
  });
  final DateTime hasta;
  final Duration desfase;
  final int? retenidas, maximo;
  final VoidCallback? alTerminar;
  @override
  State<Retencion> createState() => _RetencionState();
}

class _RetencionState extends State<Retencion> {
  late final Timer reloj;
  bool avisado = false;

  Duration _restante() =>
      widget.hasta.difference(clock.now().add(widget.desfase));

  @override
  void initState() {
    super.initState();
    reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_restante() <= Duration.zero) {
        reloj.cancel();
        if (!avisado) {
          avisado = true;
          widget.alTerminar?.call();
        }
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    reloj.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final restante = _restante();
    final vigente = restante > Duration.zero;
    final anuncio = anuncioTiempo(restante);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xfffff3df),
        border: Border.all(color: naranja),
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Lucide.hourglass, size: 20, color: texto),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (vigente)
                  Text.rich(
                    TextSpan(
                      text: 'Tiempo para pagar: ',
                      children: [
                        TextSpan(
                          text: tiempoRestante(restante),
                          style: letra(peso: 700).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    style: letra(alto: 1.6),
                  ),
                // El anuncio cambia pocas veces: el lector lo lee solo
                // entonces.
                if (vigente)
                  Semantics(
                    liveRegion: true,
                    label: anuncio ?? '',
                    child: const SizedBox.shrink(),
                  )
                else
                  Semantics(
                    liveRegion: true,
                    child: Text(anuncio!, style: letra(alto: 1.6)),
                  ),
                if (widget.retenidas != null && widget.maximo != null)
                  Text(
                    textoRetenidas(widget.retenidas!, widget.maximo!),
                    style: letra(tamano: 15, color: textoSuave, alto: 1.5),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
