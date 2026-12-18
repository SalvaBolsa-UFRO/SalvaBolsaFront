/// Fuera del navegador (pruebas): se anotan las salidas a la pasarela.
final salidas = <String>[];

/// Dirección a la que vuelve la pasarela. En el teléfono,
/// `configurarMovil()` la cambia por el esquema `salvabolsa://app`.
String Function() origen = () => 'http://localhost';

/// Abre la pasarela y dice si se pudo. En el teléfono, `configurarMovil()`
/// abre el navegador.
Future<bool> Function(String url) abrirPasarela = (url) async {
  salidas.add(url);
  return true;
};

/// Dirección base de la app, para que la pasarela sepa a dónde volver.
String origenWeb() => origen();

Future<bool> irAPasarela(String url) => abrirPasarela(url);
