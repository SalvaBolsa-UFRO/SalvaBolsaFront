const descubrir = '/vecino/descubrir', resumen = '/comercio/resumen';

/// Términos de uso y política de privacidad (RNF-39). Pública.
const rutaTerminos = '/terminos';
const paginas = {
  '/': 'Inicio',
  '/entrar': 'Entrar',
  '/registro/vecino': 'Crear cuenta de vecino',
  '/registro/comercio': 'Registrar mi comercio',
  '/verificar-correo': 'Confirmar correo',
  '/recuperar-password': 'Recuperar contraseña',
  '/restablecer-password': 'Crear contraseña nueva',
  '/sin-permiso': 'No puedes ver esta página',
  '/ayuda': 'Ayuda',
  rutaTerminos: 'Términos de uso y privacidad',
  descubrir: 'Descubrir',
  '$descubrir/:id': 'Detalle de la bolsa',
  '/vecino/carrito': 'Carrito',
  '/vecino/carrito/:id/pago': 'Pagar el pedido',
  '/vecino/carrito/:id/resultado': 'Resultado del pago',
  '/vecino/rescates': 'Mis rescates',
  '/vecino/rescates/:id/credencial': 'Credencial de retiro',
  '/vecino/perfil': 'Perfil',
  '/vecino/perfil/datos': 'Editar datos personales',
  '/vecino/perfil/preferencias': 'Editar preferencias',
  resumen: 'Resumen semanal',
  '/comercio/productos': 'Productos guardados',
  '/comercio/productos/nuevo': 'Guardar producto',
  '/comercio/productos/:id': 'Producto guardado',
  '/comercio/productos/:id/editar': 'Editar producto',
  '/comercio/bolsas': 'Bolsas',
  '/comercio/bolsas/nueva': 'Crear una bolsa',
  '/comercio/bolsas/:id': 'Bolsa publicada',
  '/comercio/bolsas/:id/similar': 'Crear una bolsa similar',
  '/comercio/saldo': 'Saldo y retiro de fondos',
  '/comercio/saldo/retiros/:id': 'Retiro de fondos',
  '/comercio/local': 'Perfil del local',
  '/comercio/validar': 'Validar retiro',
  '/comercio/ayuda': 'Ayuda',
};

/// Páginas solo para quien no ha entrado (RF-01, RF-02 y RF-04). Las
/// direcciones de los enlaces del correo las arma el backend.
const sinSesion = {
  '/entrar',
  '/registro/vecino',
  '/registro/comercio',
  '/recuperar-password',
  '/restablecer-password',
};

String? rolNecesario(String ruta) {
  if (ruta.startsWith('/comercio/')) return 'COMERCIANTE';
  if (ruta.startsWith('/vecino/') &&
      ruta != descubrir &&
      !ruta.startsWith('$descubrir/')) {
    return 'VECINO';
  }
  return null;
}

String inicioDe(String? rol) => rol == 'COMERCIANTE'
    ? resumen
    : rol == 'VECINO'
    ? descubrir
    : '/';
String despuesDeEntrar(String? volver, String rol) {
  final uri = Uri.tryParse(volver ?? '');
  if (uri != null &&
      !uri.hasScheme &&
      !uri.hasAuthority &&
      !uri.path.contains('\\') &&
      rolNecesario(uri.path) == rol) {
    final valido = esPagina(uri.path);
    if (valido) return uri.toString();
  }
  return inicioDe(rol);
}

/// Si [ruta] corresponde al [patron] de una página (los `:id` aceptan
/// cualquier segmento).
bool coincide(String patron, String ruta) {
  final regla = patron
      .split('/')
      .map((s) => s.startsWith(':') ? '[^/]+' : RegExp.escape(s))
      .join('/');
  return RegExp('^$regla\$').hasMatch(ruta);
}

/// Si [ruta] corresponde a una página de la app.
bool esPagina(String ruta) => paginas.keys.any((p) => coincide(p, ruta));

/// Pestañas de la barra inferior del teléfono y el inicio: desde ellas, el
/// botón Atrás de Android sale de la app.
const raices = {
  '/',
  descubrir,
  '/vecino/rescates',
  '/vecino/perfil',
  resumen,
  '/comercio/bolsas',
  '/comercio/validar',
  '/comercio/saldo',
};

/// Página a la que lleva el botón Atrás en el teléfono: la más cercana hacia
/// arriba en la dirección, o null en una pestaña raíz.
String? rutaPadre(String ruta) {
  if (raices.contains(ruta)) return null;
  final partes = ruta.split('/')..removeWhere((p) => p.isEmpty);
  while (partes.isNotEmpty) {
    partes.removeLast();
    final candidata = '/${partes.join('/')}';
    if (candidata == '/vecino') return descubrir;
    if (candidata == '/comercio') return resumen;
    if (candidata == '/' || esPagina(candidata)) return candidata;
  }
  return '/';
}
