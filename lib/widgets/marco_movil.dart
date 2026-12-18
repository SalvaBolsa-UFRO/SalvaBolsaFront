part of 'marco.dart';

/// Opciones del comercio que caben en la barra inferior del teléfono; el
/// resto va en "Más".
const _barraComercio = <Opcion>[
  ('Resumen', resumen, Lucide.layoutDashboard),
  ('Bolsas', '/comercio/bolsas', Lucide.shoppingBag),
  ('Validar', '/comercio/validar', Lucide.qrCode),
  ('Saldo', '/comercio/saldo', Lucide.wallet),
];
final _naranjaSuave = Color.alphaBlend(
  naranja.withValues(alpha: .35),
  Colors.white,
);
const _masComercio = <Opcion>[
  ('Productos', '/comercio/productos', Lucide.package),
  ('Perfil del local', '/comercio/local', Lucide.store),
  ('Ayuda', '/comercio/ayuda', Lucide.circleQuestionMark),
];

/// Carcasa de la app en el teléfono: barra superior con el título y la
/// flecha atrás, contenido sin el pie de la web y barra inferior por rol.
extension _Movil on _MarcoState {
  Widget _movil(BuildContext context, Widget cuerpo, String titulo) {
    final ruta = widget.ruta;
    final comercio = ruta.startsWith('/comercio/');
    final vecino = ruta.startsWith('/vecino/');
    // Solo la pantalla en primer plano: la que se va también se redibuja.
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      historial.registrar(GoRouterState.of(context).uri.toString());
    }
    // Atrás vuelve a la pantalla anterior; si se llegó directo (un enlace),
    // a la de arriba en la dirección.
    final padre = historial.anterior() ?? rutaPadre(widget.ubicacion);
    final inicio = ruta == '/';
    final sesion = widget.cliente.sesion;
    final tieneBarraInferior = comercio || (vecino && sesion.rol == 'VECINO');
    final zona = ruta == descubrir && sesion.rol == 'VECINO'
        ? Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: _Zona(
              key: ValueKey(sesion.token),
              perfil: widget.perfil,
              maximo: MediaQuery.sizeOf(context).width - 40,
            ),
          )
        : null;
    final contenido = inicio
        ? cuerpo
        : CustomScrollView(
            key: ValueKey(ruta),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                sliver: SliverToBoxAdapter(
                  child: TituloPantalla(
                    texto: titulo,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ?zona,
                        AccionMovil(destino: accionMovil, child: cuerpo),
                        if (ruta == '/vecino/perfil') ...[
                          const SizedBox(height: 32),
                          _salir(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
    // PopScope, y no BackButtonListener: con el Atrás predictivo de Android
    // el sistema solo entrega el gesto a la app si una ruta lo reclama.
    return PopScope(
      canPop: padre == null,
      onPopInvokedWithResult: (salio, _) {
        if (!salio && padre != null) context.go(padre);
      },
      child: Title(
        title: '$titulo · SalvaBolsa',
        color: verdeOscuro,
        child: Scaffold(
          backgroundColor: crema,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                if (!inicio) _barraSuperior(context, titulo, padre, vecino),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: contenido),
                      _salto(),
                    ],
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: accionMovil,
                  builder: (_, accion, _) => accion == null
                      ? const SizedBox.shrink()
                      : DecoratedBox(
                          decoration: const BoxDecoration(
                            color: crema,
                            border: Border(top: BorderSide(color: borde)),
                          ),
                          child: SafeArea(
                            top: false,
                            bottom: !tieneBarraInferior,
                            minimum: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                            child: accion,
                          ),
                        ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: comercio
              ? _barraComercioMovil(context)
              : vecino && sesion.rol == 'VECINO'
              ? _barraInferior(context)
              : null,
        ),
      ),
    );
  }

  Widget _barraSuperior(
    BuildContext context,
    String titulo,
    String? padre,
    bool vecino,
  ) => Container(
    height: 60,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: const BoxDecoration(
      color: crema,
      border: Border(bottom: BorderSide(color: borde)),
    ),
    child: Row(
      children: [
        if (padre != null)
          IconButton(
            tooltip: 'Atrás',
            iconSize: 22,
            color: verdeOscuro,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => context.go(padre),
            icon: const Icon(Lucide.arrowLeft),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Image.asset(
              'assets/imagenes/marca.png',
              width: 28,
              height: 28,
              excludeFromSemantics: true,
            ),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: letra(
                titulo: true,
                tamano: 21,
                peso: 700,
                alto: 1.2,
                color: verdeOscuro,
              ),
            ),
          ),
        ),
        if (vecino && widget.cliente.sesion.rol == 'VECINO')
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 6),
            child: _carrito()!.first,
          ),
      ],
    ),
  );

  Widget _salir() => Boton(
    'Salir',
    variante: Variante.claro,
    icono: Lucide.logOut,
    ancho: true,
    alPulsar: _cerrarSesion,
  );

  // Al cerrar la sesión el router saca esta página (pide entrar), así que se
  // navega con el router tomado antes, no con el contexto de la página.
  Future<void> _cerrarSesion() async {
    final router = GoRouter.of(context);
    await widget.cliente.cerrarSesion();
    router.go('/');
  }

  /// Barra del comercio: Validar al centro y destacado, porque es lo que se
  /// usa en el mostrador con el vecino esperando.
  Widget _barraComercioMovil(BuildContext context) {
    final enMas = _masComercio.any((o) => activo(o.$2));
    Widget pestana(Opcion o, {bool destacada = false}) {
      final esActivo = activo(o.$2);
      final color = esActivo ? verdeOscuro : textoSuave;
      return Expanded(
        child: Semantics(
          selected: esActivo,
          button: true,
          child: InkResponse(
            onTap: () => context.go(o.$2),
            containedInkWell: true,
            highlightShape: BoxShape.rectangle,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (destacada)
                  Container(
                    key: const Key('pastilla-validar'),
                    width: 52,
                    height: 36,
                    decoration: BoxDecoration(
                      // Naranja suave sin seleccionar: destaca sin parecer
                      // la pestaña activa.
                      color: esActivo ? verdeOscuro : _naranjaSuave,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      o.$3,
                      size: 22,
                      color: esActivo ? Colors.white : verdeOscuro,
                    ),
                  )
                else
                  SizedBox(
                    height: 36,
                    child: Icon(o.$3, size: 22, color: color),
                  ),
                const SizedBox(height: 4),
                Text(
                  o.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: letra(
                    tamano: 13,
                    peso: esActivo ? 650 : 450,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: borde)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              for (final (i, o) in _barraComercio.indexed)
                pestana(o, destacada: i == 2),
              Expanded(
                child: Semantics(
                  selected: enMas,
                  button: true,
                  child: InkResponse(
                    onTap: () => _abrirMas(context),
                    containedInkWell: true,
                    highlightShape: BoxShape.rectangle,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 36,
                          child: Icon(
                            Lucide.menu,
                            size: 22,
                            color: enMas ? verdeOscuro : textoSuave,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Más',
                          style: letra(
                            tamano: 13,
                            peso: enMas ? 650 : 450,
                            color: enMas ? verdeOscuro : textoSuave,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirMas(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: crema,
    showDragHandle: true,
    builder: (hoja) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final o in _masComercio)
              _filaMas(o.$1, o.$3, () {
                Navigator.pop(hoja);
                context.go(o.$2);
              }, activa: activo(o.$2)),
            const Divider(color: borde, height: 17),
            _filaMas('Salir', Lucide.logOut, () {
              Navigator.pop(hoja);
              _cerrarSesion();
            }),
          ],
        ),
      ),
    ),
  );

  Widget _filaMas(
    String texto,
    IconData icono,
    VoidCallback alPulsar, {
    bool activa = false,
  }) => Semantics(
    selected: activa,
    child: TextButton(
      style: estiloBoton(
        fondo: activa ? verdeSuave : null,
        color: verdeOscuro,
        peso: activa ? 650 : 500,
        alto: 56,
        alineacion: Alignment.centerLeft,
        relleno: const EdgeInsets.symmetric(horizontal: 16),
      ),
      onPressed: alPulsar,
      child: Row(
        children: [
          Icon(icono, size: 22),
          const SizedBox(width: 16),
          Flexible(child: Text(texto)),
        ],
      ),
    ),
  );
}
