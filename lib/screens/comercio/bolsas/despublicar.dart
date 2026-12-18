import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/publicacion.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/publicaciones.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/piezas.dart';

/// Pide la cantidad y confirma antes de despublicar (RF-11). Devuelve el
/// resultado, o null si se canceló.
Future<Despublicadas?> preguntarDespublicar(
  BuildContext context,
  Cliente cliente,
  PublicacionComercio p,
) => showDialog<Despublicadas>(
  context: context,
  barrierColor: verdeOscuro.withValues(alpha: .6),
  builder: (_) => _VentanaDespublicar(cliente: cliente, p: p),
);

/// Aviso tras despublicar: dice cuántas se despublicaron de verdad (A1).
String avisoDespublicadas(Despublicadas d) => d.cantidad == 1
    ? 'Despublicamos 1 bolsa.'
    : 'Despublicamos ${d.cantidad} bolsas.';

class _VentanaDespublicar extends StatefulWidget {
  const _VentanaDespublicar({required this.cliente, required this.p});
  final Cliente cliente;
  final PublicacionComercio p;
  @override
  State<_VentanaDespublicar> createState() => _VentanaDespublicarState();
}

class _VentanaDespublicarState extends State<_VentanaDespublicar> {
  late final cantidad = TextEditingController(
    text: '${widget.p.conteo.disponible}',
  );
  final foco = FocusNode();
  bool enviando = false;
  String? errorCantidad, error;

  Future<void> despublicar() async {
    if (enviando) return;
    final n = leerPesos(cantidad.text);
    if (n == null) {
      setState(() => errorCantidad = 'Escribe una cantidad entera de 1 o más.');
      enfocarError(foco);
      return;
    }
    setState(() {
      enviando = true;
      errorCantidad = error = null;
    });
    try {
      final d = await widget.cliente.despublicarBolsas(
        widget.p.publicacionId,
        n,
      );
      if (mounted) Navigator.of(context).pop(d);
    } catch (fallo) {
      if (mounted) {
        setState(() {
          error = comoErrorApi(fallo).mensaje;
          enviando = false;
        });
      }
    }
  }

  @override
  void dispose() {
    cantidad.dispose();
    foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.p.conteo;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Titulo('¿Despublicar bolsas?', tamano: 24, nivel: 2),
              const SizedBox(height: 12),
              Text(
                'Dejarán de verse en Descubrir. Solo se despublican las '
                'disponibles: las reservadas o pagadas se mantienen.',
                style: letra(alto: 1.6),
              ),
              const SizedBox(height: 20),
              Campo(
                nombre: 'Cantidad a despublicar',
                ayuda:
                    '${c.disponible == 1 ? 'Hay 1 bolsa disponible' : 'Hay ${c.disponible} bolsas disponibles'}. '
                    'Si pides más, se despublican solo esas.',
                error: errorCantidad,
                child: CampoTexto(
                  controlador: cantidad,
                  foco: foco,
                  corto: true,
                  soloNumeros: true,
                  pista: 'Ej.: 1',
                  invalido: errorCantidad != null,
                  alEnviar: despublicar,
                ),
              ),
              const SizedBox(height: 12),
              MensajeError(error),
              const SizedBox(height: 20),
              Acciones(
                derecha: true,
                children: [
                  Boton(
                    'Cancelar',
                    variante: Variante.claro,
                    alPulsar: enviando
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                  Boton(
                    enviando ? 'Despublicando…' : 'Sí, despublicar',
                    alPulsar: enviando ? null : despublicar,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
