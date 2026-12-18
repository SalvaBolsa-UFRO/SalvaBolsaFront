final _tokenCorreo = RegExp(r'^[A-Za-z0-9_-]{16,}$');

/// Lee un token pegado o el parámetro de un enlace del correo de SalvaBolsa.
/// La ruta opcional evita usar enlaces de confirmación y recuperación al revés.
String? tokenDeEnlace(String texto, {String? ruta}) {
  final valor = texto.trim();
  if (_tokenCorreo.hasMatch(valor)) return valor;

  final uri = Uri.tryParse(valor);
  if (uri == null || uri.host.isEmpty) return null;
  final web = uri.scheme == 'http' || uri.scheme == 'https';
  final movil = uri.scheme == 'salvabolsa' && uri.host == 'app';
  if (!web && !movil) return null;
  if (ruta != null && !uri.path.endsWith(ruta)) return null;

  try {
    final tokens = uri.queryParametersAll['token'];
    if (tokens == null || tokens.length != 1) return null;
    return _tokenCorreo.hasMatch(tokens.single) ? tokens.single : null;
  } on FormatException {
    return null;
  }
}
