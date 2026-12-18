import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../services/cliente.dart';
import '../screens/comercio/local/perfil_local.dart';
import '../screens/comercio/bolsas/detalle.dart';
import '../screens/comercio/bolsas/lista.dart';
import '../screens/comercio/bolsas/publicar.dart';
import '../screens/comercio/productos/detalle.dart';
import '../screens/comercio/productos/formulario_producto.dart';
import '../screens/comercio/productos/lista.dart';
import '../screens/comercio/resumen/resumen.dart';
import '../screens/comercio/saldo/saldo.dart';
import '../screens/comercio/validar/validar_retiro.dart';
import '../screens/publico/ayuda.dart';
import '../screens/publico/entrar.dart';
import '../screens/publico/bienvenida.dart';
import '../screens/publico/inicio.dart';
import '../services/plataforma.dart';
import '../screens/publico/recuperar_password.dart';
import '../screens/publico/registro_comercio.dart';
import '../screens/publico/registro_vecino.dart';
import '../screens/publico/terminos.dart';
import '../screens/publico/verificar_correo.dart';
import '../screens/vecino/compra/carrito.dart';
import '../screens/vecino/compra/pago.dart';
import '../screens/vecino/compra/reglas_compra.dart';
import '../screens/vecino/compra/resultado.dart';
import '../screens/vecino/descubrir/detalle_bolsa.dart';
import '../screens/vecino/descubrir/filtros.dart';
import '../screens/vecino/descubrir/pagina_descubrir.dart';
import '../screens/vecino/perfil/editar_perfil.dart';
import '../screens/vecino/perfil/perfil.dart';
import '../screens/vecino/rescates/credencial.dart';
import '../screens/vecino/rescates/reglas_rescates.dart';
import '../screens/vecino/rescates/rescates.dart';
import '../services/perfil_vecino.dart';
import '../services/sesion/sesion.dart';
import '../widgets/formulario.dart';
import '../widgets/iconos.dart';
import '../widgets/marco.dart';
import '../widgets/piezas.dart';
import 'rutas.dart';
import 'tema.dart';

class Aplicacion extends StatefulWidget {
  const Aplicacion({
    super.key,
    this.inicial,
    this.transporte,
    this.direccion = direccionApi,
    this.reloj = DateTime.now,
  });
  final String? inicial;
  final http.Client? transporte;
  final String direccion;

  /// Hora actual; las pruebas la fijan.
  final DateTime Function() reloj;
  @override
  State<Aplicacion> createState() => _AplicacionState();
}

class _AplicacionState extends State<Aplicacion> {
  final sesion = Sesion();
  late final transporte = widget.transporte ?? http.Client();
  late final cliente = Cliente(sesion, transporte, direccion: widget.direccion);
  late final perfil = PerfilVecino(cliente);
  final avisos = Avisos();
  final marcas = MarcasPago();
  final visitas = _Visitas();
  late final router = GoRouter(
    observers: [visitas],
    initialLocation: widget.inicial,
    refreshListenable: sesion,
    redirect: (context, state) {
      final ruta = state.matchedLocation;
      // En el teléfono un enlace salvabolsa:// a una ruta que no existe abre
      // la pestaña de inicio, no la página de error de la web.
      if (Plataforma.movil && state.error != null) {
        return inicioDe(sesion.rol);
      }
      if (state.error != null) return null;
      // En el teléfono quien ya entró parte en su pestaña, no en la portada.
      if (Plataforma.movil && ruta == '/' && sesion.rol != null) {
        return inicioDe(sesion.rol);
      }
      if (ruta == '/entrar' && sesion.rol != null) {
        return despuesDeEntrar(
          state.uri.queryParameters['volver'],
          sesion.rol!,
        );
      }
      if (sinSesion.contains(ruta) && sesion.rol != null) {
        return inicioDe(sesion.rol);
      }
      final requerido = rolNecesario(ruta);
      if (requerido == null || requerido == sesion.rol) return null;
      if (sesion.rol == null) {
        return Uri(
          path: '/entrar',
          queryParameters: {'volver': state.uri.toString()},
        ).toString();
      }
      return '/sin-permiso';
    },
    routes: [
      GoRoute(path: '/vecino', redirect: (_, _) => descubrir),
      GoRoute(path: '/comercio', redirect: (_, _) => resumen),
      for (final entrada in paginas.entries)
        GoRoute(
          path: entrada.key,
          // Cambio de página instantáneo, como en la web anterior: sin el
          // zoom de Material, que movía también el encabezado y el pie.
          pageBuilder: (context, state) => NoTransitionPage(
            key: state.pageKey,
            child: ListenableBuilder(
              listenable: sesion,
              builder: (_, _) => Marco(
                ruta: entrada.key,
                ubicacion: state.uri.path,
                visitas: visitas.cambios,
                cliente: cliente,
                perfil: perfil,
                avisos: avisos,
                child: _contenido(context, entrada.key, state),
              ),
            ),
          ),
        ),
    ],
    errorPageBuilder: (context, state) => NoTransitionPage(
      key: state.pageKey,
      child: Marco(
        ruta: '',
        ubicacion: state.uri.path,
        visitas: visitas.cambios,
        cliente: cliente,
        perfil: perfil,
        avisos: avisos,
        child: MensajePagina(
          titulo: 'No encontramos esta página',
          detalle: 'Revisa la dirección o vuelve al inicio.',
          icono: Lucide.searchX,
          children: [
            Boton('Volver al inicio', alPulsar: () => context.go('/')),
          ],
        ),
      ),
    ),
  );

  Widget _contenido(BuildContext context, String ruta, GoRouterState state) {
    if (ruta == '/') {
      return Plataforma.movil ? const Bienvenida() : const Inicio();
    }
    final id = state.pathParameters['id'];
    switch (ruta) {
      case resumen:
        return PaginaResumen(
          cliente: cliente,
          semana: state.uri.queryParameters['semana'],
        );
      case '/comercio/productos':
        return ListaProductos(cliente: cliente);
      case '/comercio/productos/nuevo':
        return FormularioProductoPagina(cliente: cliente, avisos: avisos);
      case '/comercio/productos/:id':
        return DetalleProducto(
          key: ValueKey(id),
          cliente: cliente,
          avisos: avisos,
          id: id!,
        );
      case '/comercio/productos/:id/editar':
        return FormularioProductoPagina(
          key: ValueKey(id),
          cliente: cliente,
          avisos: avisos,
          id: id,
        );
      case rutaRescates:
        return PaginaRescates(
          cliente: cliente,
          filtros: leerFiltros(state.uri.queryParametersAll),
        );
      case '/comercio/bolsas':
        final q = state.uri.queryParameters;
        final pagina = (int.tryParse(q['pagina'] ?? '') ?? 1) - 1;
        return ListaBolsas(
          key: ValueKey(state.uri.toString()),
          cliente: cliente,
          avisos: avisos,
          fecha: RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(q['fecha'] ?? '')
              ? q['fecha']
              : null,
          pagina: pagina < 0 ? 0 : pagina,
          reloj: widget.reloj,
        );
      case '/comercio/bolsas/:id':
        return DetallePublicacion(
          key: ValueKey(id),
          cliente: cliente,
          avisos: avisos,
          id: id!,
        );
      case '/comercio/bolsas/nueva':
        final producto = state.uri.queryParameters['producto'];
        return PaginaPublicar(
          key: ValueKey(producto),
          cliente: cliente,
          avisos: avisos,
          productoId: producto,
          reloj: widget.reloj,
        );
      case '/comercio/bolsas/:id/similar':
        return PaginaPublicar(
          key: ValueKey(id),
          cliente: cliente,
          avisos: avisos,
          similarId: id,
          reloj: widget.reloj,
        );
      case descubrir:
        return PaginaDescubrir(
          cliente: cliente,
          filtros: FiltrosDescubrir.leer(state.uri.queryParametersAll),
          rol: sesion.rol,
          token: sesion.token,
        );
      case '$descubrir/:id':
        return PaginaDetalleBolsa(
          key: ValueKey(state.uri.toString()),
          cliente: cliente,
          id: id!,
          rol: sesion.rol,
          filtros: FiltrosDescubrir.leer(state.uri.queryParametersAll),
        );
      case '/comercio/validar':
        return PaginaValidar(cliente: cliente);
      case rutaSaldo:
        return PaginaSaldo(
          cliente: cliente,
          avisos: avisos,
          pagina: _pagina(state.uri.queryParameters['pagina']),
          paginaMovimientos: _pagina(state.uri.queryParameters['movimientos']),
          filtro: FiltroMovimientos.leer(state.uri.queryParameters),
        );
      case '/comercio/saldo/retiros/:id':
        return PaginaRetiroFondos(key: ValueKey(id), cliente: cliente, id: id!);
      case rutaLocal:
        return PaginaLocal(cliente: cliente, avisos: avisos);
      case rutaCarrito:
        return PaginaCarrito(cliente: cliente);
      case '/vecino/carrito/:id/pago':
        return PaginaPago(
          key: ValueKey(id),
          cliente: cliente,
          pedidoId: id!,
          marcas: marcas,
        );
      case '/vecino/carrito/:id/resultado':
        return PaginaResultadoPago(
          key: ValueKey(id),
          cliente: cliente,
          pedidoId: id!,
        );
      case '/vecino/rescates/:id/credencial':
        return PaginaCredencial(
          key: ValueKey(id),
          cliente: cliente,
          pedidoId: id!,
        );
      case rutaPerfil:
        return PaginaPerfil(perfil: perfil);
      case '/vecino/perfil/datos':
        return EditarDatos(perfil: perfil, avisos: avisos);
      case '/vecino/perfil/preferencias':
        return EditarPreferencias(perfil: perfil, avisos: avisos);
      case '/registro/vecino':
        return RegistroVecino(cliente: cliente);
      case '/registro/comercio':
        return RegistroComercio(cliente: cliente);
      case '/verificar-correo':
        return VerificarCorreo(
          key: ValueKey(state.uri.queryParameters['token']),
          cliente: cliente,
          token: state.uri.queryParameters['token'],
          correo: state.uri.queryParameters['correo'],
          rol: sesion.rol,
        );
      case '/recuperar-password':
        return RecuperarPassword(cliente: cliente);
      case '/restablecer-password':
        return RestablecerPassword(
          key: ValueKey(state.uri.queryParameters['token']),
          cliente: cliente,
          token: state.uri.queryParameters['token'],
        );
      case '/ayuda':
        return PaginaAyuda(
          recorrido: Recorrido.elegir(
            state.uri.queryParameters['recorrido'],
            sesion.rol,
          ),
        );
      case rutaTerminos:
        return const PaginaTerminos();
      case '/comercio/ayuda':
        return const PaginaAyuda(recorrido: Recorrido.comercio, elegir: false);
    }
    final titulo = paginas[ruta]!;
    if (ruta == '/sin-permiso') {
      return MensajePagina(
        titulo: titulo,
        detalle: 'Es para otro tipo de cuenta.',
        icono: Lucide.lock,
        children: [
          Boton(
            sesion.rol == null ? 'Ir al inicio' : 'Ir a mi página',
            alPulsar: () => context.go(inicioDe(sesion.rol)),
          ),
        ],
      );
    }
    if (ruta == '/entrar') {
      return PaginaEntrar(
        cliente: cliente,
        pedida: state.uri.queryParameters['volver'] != null,
        vencida: sesion.vencida,
      );
    }
    return MensajePagina(
      titulo: titulo,
      detalle: 'Estamos preparando esta sección.',
      icono: Lucide.hammer,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sesion,
    builder: (_, _) => MaterialApp.router(
      title: 'SalvaBolsa',
      theme: tema,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'CL'),
      supportedLocales: const [Locale('es', 'CL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  );
  @override
  void dispose() {
    router.dispose();
    visitas.cambios.dispose();
    perfil.dispose();
    avisos.dispose();
    sesion.dispose();
    if (widget.transporte == null) transporte.close();
    super.dispose();
  }
}

class _Visitas extends NavigatorObserver {
  final cambios = ValueNotifier(0);
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (previousTopRoute != null) cambios.value++;
  }
}

/// "?pagina=2" → 1. Las páginas se cuentan desde 1 en la dirección.
int _pagina(String? texto) {
  final n = (int.tryParse(texto ?? '') ?? 1) - 1;
  return n < 0 ? 0 : n;
}
