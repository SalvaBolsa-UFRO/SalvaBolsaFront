import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../app/tema.dart';
import '../widgets/piezas.dart';

/// Abre la cámara a pantalla completa y devuelve el contenido del primer QR
/// leído, o null si la persona vuelve atrás o no da permiso de cámara.
Future<String?> abrirEscaner(BuildContext context) =>
    Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const PaginaEscaner()));

class PaginaEscaner extends StatefulWidget {
  const PaginaEscaner({super.key});
  @override
  State<PaginaEscaner> createState() => _PaginaEscanerState();
}

class _PaginaEscanerState extends State<PaginaEscaner> {
  final camara = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool listo = false;

  void leer(BarcodeCapture captura) {
    final valor = captura.barcodes.firstOrNull?.rawValue;
    if (listo || valor == null || valor.isEmpty) return;
    listo = true;
    Navigator.of(context).pop(valor);
  }

  @override
  void dispose() {
    camara.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: verdeOscuro,
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: camara,
          onDetect: leer,
          errorBuilder: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'No se pudo usar la cámara. Vuelve y escribe el código de '
                'respaldo de 6 dígitos.',
                textAlign: TextAlign.center,
                style: letra(color: crema, peso: 600, alto: 1.6),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Apunta al QR de la credencial del vecino',
                  style: letra(color: crema, peso: 600, tamano: 18, alto: 1.4),
                ),
                const Spacer(),
                Boton(
                  'Escribir el código',
                  variante: Variante.claro,
                  ancho: true,
                  alPulsar: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
