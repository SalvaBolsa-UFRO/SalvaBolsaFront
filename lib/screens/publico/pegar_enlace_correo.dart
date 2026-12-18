import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/enlace_correo.dart';
import '../../widgets/formulario.dart';
import '../../widgets/piezas.dart';

class PegarEnlaceCorreo extends StatefulWidget {
  const PegarEnlaceCorreo({super.key, required this.ruta});
  final String ruta;

  @override
  State<PegarEnlaceCorreo> createState() => _PegarEnlaceCorreoState();
}

class _PegarEnlaceCorreoState extends State<PegarEnlaceCorreo> {
  final enlace = TextEditingController();
  final foco = FocusNode();
  String? error;

  void continuar() {
    final token = tokenDeEnlace(enlace.text, ruta: widget.ruta);
    if (token == null) {
      setState(() => error = 'El enlace no es válido.');
      enfocarError(foco);
      return;
    }
    context.go(
      Uri(path: widget.ruta, queryParameters: {'token': token}).toString(),
    );
  }

  @override
  void dispose() {
    enlace.dispose();
    foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Formulario(
    children: [
      Campo(
        nombre: 'Pega el enlace del correo',
        error: error,
        child: CampoTexto(
          controlador: enlace,
          foco: foco,
          invalido: error != null,
          teclado: TextInputType.url,
          alEnviar: continuar,
        ),
      ),
      Boton('Continuar', ancho: true, alPulsar: continuar),
    ],
  );
}
