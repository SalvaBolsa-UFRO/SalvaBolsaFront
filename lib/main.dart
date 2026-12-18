import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:http/http.dart' as http;

import 'app/aplicacion.dart';
import 'plataforma/escaner.dart';
import 'plataforma/movil.dart';
import 'services/camara/camara.dart';
import 'services/cliente.dart';
import 'services/configuracion.dart';
import 'services/plataforma.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  final String direccion;
  if (kIsWeb) {
    usePathUrlStrategy();
    final cliente = http.Client();
    final origen = Uri.base.resolve('/');
    try {
      direccion = await leerDireccionApi(cliente, origen);
    } finally {
      cliente.close();
    }
    // Habilita el escáner QR si hay cámara disponible.
    if (await hayCamara()) Plataforma.escanearQr = abrirEscaner;
  } else {
    direccion = direccionApi;
    await configurarMovil();
  }
  runApp(Aplicacion(direccion: direccion));
}
