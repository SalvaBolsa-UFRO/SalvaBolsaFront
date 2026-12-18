import 'package:material_ui/material_ui.dart';

import '../../../models/comercio.dart';
import '../../../widgets/formulario.dart';
import 'reglas_local.dart';

/// Horario del mismo día, compartido por el registro y la edición del local.
class HorarioRetiro extends StatelessWidget {
  const HorarioRetiro({
    super.key,
    required this.cierre,
    required this.inicio,
    required this.fin,
    required this.focos,
    required this.errores,
    required this.alCambiar,
    this.prefijo = '',
    this.guardado,
  });

  final String? cierre, inicio, fin;
  final PerfilLocal? guardado;
  final String prefijo;
  final Map<String, FocusNode> focos;
  final Map<String, String> errores;
  final void Function(String cierre, String? inicio, String? fin) alCambiar;

  @override
  Widget build(BuildContext context) {
    Widget lista(
      String clave,
      String nombreCampo,
      String? valor,
      List<String> opciones,
      ValueChanged<String> alCambiar, {
      String? ayuda,
      bool activo = true,
    }) {
      final campo = '$prefijo$clave';
      return Campo(
        nombre: nombreCampo,
        ayuda: ayuda,
        error: activo ? errores[campo] : null,
        child: CampoLista<String>(
          valor: valor != null && opciones.contains(valor) ? valor : null,
          pista: activo ? 'Elige la hora' : 'Elige primero el cierre',
          opciones: {for (final h in opciones) h: h},
          foco: focos[campo],
          activo: activo,
          invalido: activo && errores.containsKey(campo),
          alCambiar: alCambiar,
        ),
      );
    }

    final horasCierre = cuartosDeHora(
      despues: '00:00',
      actual: guardado?.horaCierre,
    );
    final horasInicio = cuartosDeHora(
      hasta: cierre,
      actual: guardado?.inicioRetiro,
    )..remove(cierre);
    final horasFin = cuartosDeHora(
      despues: inicio,
      hasta: cierre,
      actual: guardado?.finRetiro,
    );
    // Si el local ya cierra fuera de un cuarto de hora, se puede retirar
    // hasta ese mismo minuto.
    if (cierre != null && !horasFin.contains(cierre)) horasFin.add(cierre!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        lista('horaCierre', 'Hora de cierre', cierre, horasCierre, (v) {
          final desde = inicio != null && inicio!.compareTo(v) < 0
              ? inicio
              : null;
          final hasta = fin != null && fin!.compareTo(v) <= 0 ? fin : null;
          alCambiar(v, desde, desde == null ? null : hasta);
        }, ayuda: 'Formato de 24 horas.'),
        const SizedBox(height: 28),
        lista(
          'horarioHabitualRetiro.inicio',
          'Horario habitual de retiro: desde',
          inicio,
          horasInicio,
          (v) => alCambiar(
            cierre!,
            v,
            fin != null && fin!.compareTo(v) > 0 ? fin : null,
          ),
          activo: cierre != null,
        ),
        if (inicio != null) ...[
          const SizedBox(height: 28),
          lista(
            'horarioHabitualRetiro.fin',
            'Horario habitual de retiro: hasta',
            fin,
            horasFin,
            (v) => alCambiar(cierre!, inicio, v),
            ayuda: 'El retiro debe terminar a más tardar a las $cierre.',
          ),
        ],
      ],
    );
  }
}
