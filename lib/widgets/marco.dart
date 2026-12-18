import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/historial.dart';
import '../app/rutas.dart';
import '../app/tema.dart';
import '../services/autenticacion.dart';
import '../services/cliente.dart';
import '../services/formato.dart';
import '../services/perfil_vecino.dart';
import '../services/plataforma.dart';
import 'accion_movil.dart';
import 'formulario.dart';
import 'iconos.dart';
import 'piezas.dart';

part 'marco_movil.dart';

typedef Opcion = (String, String, IconData);

const vecinos = <Opcion>[
  ('Descubre', descubrir, Lucide.compass),
  ('Mis rescates', '/vecino/rescates', Lucide.shoppingBag),
  ('Perfil', '/vecino/perfil', Lucide.user),
];
const comercios = <Opcion>[
  ('Resumen', resumen, Lucide.layoutDashboard),
  ('Productos', '/comercio/productos', Lucide.package),
  ('Bolsas', '/comercio/bolsas', Lucide.shoppingBag),
  ('Saldo', '/comercio/saldo', Lucide.wallet),
  ('Perfil del local', '/comercio/local', Lucide.store),
  ('Ayuda', '/comercio/ayuda', Lucide.circleQuestionMark),
];

/// Marco de cada página: encabezado, menú, contenido y pie.
/// El público y el vecino usan la barra superior; el comercio, la lateral.
class Marco extends StatefulWidget {
  const Marco({
    super.key,
    required this.ruta,
    required this.visitas,
    required this.ubicacion,
    required this.cliente,
    required this.perfil,
    required this.avisos,
    required this.child,
  });
  final String ruta, ubicacion;
  final ValueListenable<int> visitas;
  final Cliente cliente;
  final PerfilVecino perfil;
  final Avisos avisos;
  final Widget child;
  @override
  State<Marco> createState() => _MarcoState();
}

class _MarcoState extends State<Marco> {
  final accionMovil = ValueNotifier<Widget?>(null);
  final contenido = FocusNode(
    debugLabel: 'Contenido principal',
    skipTraversal: true,
  );
  bool mostrarSalto = false;

  @override
  void initState() {
    super.initState();
    widget.visitas.addListener(enfocarPagina);
    if (widget.visitas.value > 0) enfocarPagina();
    borrarAvisoAjeno();
  }

  // El aviso de otra página se borra al llegar a esta.
  void borrarAvisoAjeno() {
    if (widget.avisos.ruta == null || widget.avisos.ruta == widget.ubicacion) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.avisos.ruta != widget.ubicacion) widget.avisos.borrar();
    });
  }

  @override
  void didUpdateWidget(Marco anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.ubicacion != widget.ubicacion) {
      enfocarPagina();
      borrarAvisoAjeno();
    }
  }

  // Al cambiar de página, el teclado y el lector comienzan en el contenido.
  void enfocarPagina() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        contenido.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    widget.visitas.removeListener(enfocarPagina);
    accionMovil.dispose();
    contenido.dispose();
    super.dispose();
  }

  bool activo(String destino) =>
      widget.ruta == destino || widget.ruta.startsWith('$destino/');

  @override
  Widget build(BuildContext context) {
    final ruta = widget.ruta;
    final ancho = MediaQuery.sizeOf(context).width;
    final comercio = ruta.startsWith('/comercio/');
    final vecino = ruta.startsWith('/vecino/');
    final cuerpo = Focus(
      focusNode: contenido,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: ruta == '/'
            ? widget.child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AvisoPagina(avisos: widget.avisos, ruta: widget.ubicacion),
                  widget.child,
                ],
              ),
      ),
    );
    if (Plataforma.movil) {
      return _movil(
        context,
        cuerpo,
        ruta == '/' ? 'Inicio' : paginas[ruta] ?? 'Página no encontrada',
      );
    }
    final barraVecino = vecino && ancho <= 600;
    final qrAbajo = comercio && ancho <= 800;
    final titulo = ruta == '/'
        ? 'Rescata comida de tu barrio'
        : paginas[ruta] ?? 'Página no encontrada';
    return Title(
      title: '$titulo · SalvaBolsa',
      color: verdeOscuro,
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: comercio
                    ? _comercio(context, ancho, cuerpo)
                    : _general(context, ancho, cuerpo),
              ),
              if (qrAbajo)
                Positioned(left: 24, right: 24, bottom: 16, child: _qr()),
              _salto(),
            ],
          ),
        ),
        bottomNavigationBar: barraVecino ? _barraInferior(context) : null,
      ),
    );
  }

  // Enlace oculto que aparece al llegar con Tab y salta el menú. Conserva
  // siempre la misma forma para no perder el foco al mostrarse.
  Widget _salto() => Positioned(
    left: mostrarSalto ? 16 : 0,
    top: mostrarSalto ? 16 : 0,
    width: mostrarSalto ? null : 1,
    height: mostrarSalto ? null : 1,
    child: Opacity(
      opacity: mostrarSalto ? 1 : 0,
      child: TextButton(
        style: estiloBoton(fondo: Colors.white, linea: borde, alto: 44),
        onFocusChange: (enfocado) => setState(() => mostrarSalto = enfocado),
        onPressed: () {
          contenido.requestFocus();
          final destino = contenido.context;
          if (destino != null) Scrollable.ensureVisible(destino);
        },
        child: const Text('Saltar al contenido'),
      ),
    ),
  );

  Widget _acceso() {
    final sesion = widget.cliente.sesion;
    final dentro = sesion.token != null;
    return TextButton(
      style: estiloBoton(
        fondo: Colors.white,
        fondoEncima: arena,
        linea: borde,
        alto: 44,
        peso: 600,
        relleno: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      onPressed: () async {
        if (dentro) {
          await widget.cliente.cerrarSesion();
          if (mounted) context.go('/');
        } else {
          context.go('/entrar');
        }
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(dentro ? Lucide.logOut : Lucide.logIn, size: 18),
          const SizedBox(width: 8),
          Text(dentro ? 'Salir' : 'Entrar'),
        ],
      ),
    );
  }

  /// Acceso al carrito, solo para el vecino que entró (RF-19).
  List<Widget>? _carrito() {
    if (widget.cliente.sesion.rol != 'VECINO') return null;
    final esActivo = activo('/vecino/carrito');
    return [
      Semantics(
        selected: esActivo,
        child: Tooltip(
          message: 'Carrito',
          excludeFromSemantics: true,
          child: TextButton(
            style: estiloBoton(
              fondo: esActivo ? verdeSuave : Colors.white,
              fondoEncima: arena,
              color: verdeOscuro,
              linea: borde,
              alto: 44,
              relleno: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () => context.go('/vecino/carrito'),
            child: Semantics(
              label: 'Carrito',
              excludeSemantics: true,
              child: const Icon(Lucide.shoppingCart, size: 20),
            ),
          ),
        ),
      ),
      const SizedBox(width: 12),
    ];
  }

  Widget _qr() => Boton(
    Plataforma.escanearQr != null ? 'Validar QR' : 'Validar retiro',
    icono: Lucide.qrCode,
    ancho: true,
    alPulsar: () => context.go('/comercio/validar'),
  );

  // ---------- Público y vecino ----------

  Widget _general(BuildContext context, double ancho, Widget cuerpo) {
    final ruta = widget.ruta;
    final vecino = ruta.startsWith('/vecino/');
    final sesion = widget.cliente.sesion;
    final angosto = ancho <= 900, telefono = ancho <= 600;
    Widget? zona(double maximo, {bool separada = false}) =>
        vecino && sesion.rol == 'VECINO'
        ? _Zona(
            key: ValueKey(sesion.token),
            perfil: widget.perfil,
            maximo: maximo,
            separada: separada,
          )
        : null;
    final menu = vecino
        ? [
            for (final item in vecinos)
              _enlaceVecino(item, alto: angosto ? 52 : 72),
          ]
        : [
            _enlacePublico('Para vecinos', descubrir),
            _enlacePublico('Para comercios', resumen),
          ];
    final espacio = vecino ? 24.0 : 8.0;
    final Widget primeraLinea;
    if (!angosto) {
      final zonaAncha = zona(284, separada: true);
      primeraLinea = Row(
        children: [
          const Logo(),
          const SizedBox(width: 24),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final (i, enlace) in menu.indexed) ...[
                  if (i > 0) SizedBox(width: espacio),
                  enlace,
                ],
                if (zonaAncha != null) ...[
                  const SizedBox(width: 24),
                  Flexible(child: zonaAncha),
                ],
              ],
            ),
          ),
          const SizedBox(width: 24),
          ...?_carrito(),
          _acceso(),
        ],
      );
    } else {
      final zonaMedia = telefono ? null : zona(260);
      primeraLinea = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 8,
        children: [
          const Logo(),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              if (zonaMedia != null) ...[zonaMedia, const SizedBox(width: 24)],
              ...?_carrito(),
              _acceso(),
            ],
          ),
        ],
      );
    }
    final zonaTelefono = telefono ? zona(ancho - 48) : null;
    final cabecera = DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: borde)),
      ),
      child: Contenedor(
        child: Padding(
          padding: EdgeInsets.only(top: angosto ? 14 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: angosto ? 44 : 72),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: double.infinity, child: primeraLinea),
                ),
              ),
              if (zonaTelefono != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: zonaTelefono,
                ),
              if (angosto && !(vecino && telefono))
                Wrap(spacing: espacio, children: menu),
            ],
          ),
        ),
      ),
    );
    final Widget pagina;
    if (ruta == '/') {
      pagina = cuerpo;
    } else if (vecino) {
      pagina = Padding(
        padding: const EdgeInsets.only(top: 40, bottom: 64),
        child: Contenedor(child: cuerpo),
      );
    } else {
      pagina = Contenedor(child: cuerpo);
    }
    return CustomScrollView(
      key: ValueKey(ruta),
      slivers: [
        SliverToBoxAdapter(child: cabecera),
        SliverToBoxAdapter(child: pagina),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Align(alignment: Alignment.bottomCenter, child: _pie()),
        ),
      ],
    );
  }

  Widget _enlacePublico(String etiqueta, String destino) => TextButton(
    style: estiloBoton(
      fondoEncima: arena,
      color: texto,
      alto: 44,
      peso: 550,
      relleno: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    onPressed: () => context.go(destino),
    child: Text(etiqueta),
  );

  Widget _enlaceVecino(Opcion item, {double alto = 72, bool abajo = false}) {
    final esActivo = activo(item.$2);
    final etiqueta = Text(item.$1, textAlign: TextAlign.center);
    final boton = TextButton(
      style: estiloBoton(
        color: esActivo ? verdeOscuro : textoSuave,
        colorEncima: verdeOscuro,
        peso: esActivo ? 650 : 400,
        tamano: abajo ? 15 : 16,
        alto: alto,
        radioBorde: 0,
        relleno: abajo
            ? const EdgeInsets.symmetric(horizontal: 4, vertical: 6)
            // El borde naranja de 3 px se pinta dentro del botón, abajo.
            : const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      ),
      onPressed: () => context.go(item.$2),
      child: abajo
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.$3, size: 18),
                const SizedBox(height: 2),
                etiqueta,
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.$3, size: 18),
                const SizedBox(width: 8),
                Flexible(child: etiqueta),
              ],
            ),
    );
    return Semantics(
      selected: esActivo,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 3,
              color: esActivo ? naranja : Colors.transparent,
            ),
          ),
        ),
        child: boton,
      ),
    );
  }

  // En teléfonos el menú del vecino queda fijo abajo. Si una palabra no cabe
  // en su tercio (letra muy grande), las opciones bajan a otra línea.
  Widget _barraInferior(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: borde)),
      ),
      child: SafeArea(
        top: false,
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          children: [
            for (final item in vecinos)
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: ancho / 3),
                child: _enlaceVecino(item, alto: 72, abajo: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pie() => DecoratedBox(
    decoration: const BoxDecoration(
      color: arena,
      border: Border(top: BorderSide(color: borde)),
    ),
    child: Contenedor(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 8,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'SalvaBolsa',
                    style: letra(tamano: 15, peso: 700, color: verdeOscuro),
                  ),
                  const TextSpan(text: ' · Temuco y Padre Las Casas'),
                ],
              ),
              style: letra(tamano: 15, color: textoSuave, alto: 1.6),
            ),
            Wrap(
              spacing: 24,
              children: [
                _enlacePie('Ayuda', '/ayuda'),
                _enlacePie('Términos y privacidad', rutaTerminos),
              ],
            ),
            if (kDebugMode) _Conexion(cliente: widget.cliente),
          ],
        ),
      ),
    ),
  );

  Widget _enlacePie(String texto, String destino) => TextButton(
    style: estiloBoton(
      color: textoSuave,
      colorEncima: verdeOscuro,
      peso: 400,
      tamano: 15,
      alto: 44,
      relleno: EdgeInsets.zero,
      radioBorde: 4,
    ),
    onPressed: () => context.go(destino),
    child: Text(
      texto,
      style: const TextStyle(decoration: TextDecoration.underline),
    ),
  );

  // ---------- Comercio ----------

  Widget _comercio(BuildContext context, double ancho, Widget cuerpo) {
    final marca = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Logo(),
        Padding(
          padding: const EdgeInsets.only(left: 46, top: 4),
          child: Text(
            'Portal del comercio',
            style: letra(tamano: 14, color: textoSuave),
          ),
        ),
      ],
    );
    if (ancho > 800) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 264,
            decoration: const BoxDecoration(
              color: arena,
              border: Border(right: BorderSide(color: borde)),
            ),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              children: [
                marca,
                const SizedBox(height: 28),
                _qr(),
                const SizedBox(height: 20),
                for (final item in comercios) ...[
                  _enlaceComercio(item),
                  const SizedBox(height: 6),
                ],
                const SizedBox(height: 18),
                Align(alignment: Alignment.centerLeft, child: _acceso()),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              key: ValueKey(widget.ruta),
              slivers: [
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: anchoPagina),
                      child: Padding(
                        padding: const EdgeInsets.all(40),
                        child: cuerpo,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final cabecera = Container(
      decoration: const BoxDecoration(
        color: arena,
        border: Border(bottom: BorderSide(color: borde)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          marca,
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (_, medidas) {
              final columna = (medidas.maxWidth - 6) / 2;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in comercios)
                    SizedBox(width: columna, child: _enlaceComercio(item)),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Align(alignment: Alignment.centerLeft, child: _acceso()),
        ],
      ),
    );
    return CustomScrollView(
      key: ValueKey(widget.ruta),
      slivers: [
        SliverToBoxAdapter(child: cabecera),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 112),
            child: cuerpo,
          ),
        ),
      ],
    );
  }

  Widget _enlaceComercio(Opcion item) {
    final esActivo = activo(item.$2);
    return Semantics(
      selected: esActivo,
      child: TextButton(
        style: estiloBoton(
          fondo: esActivo ? verdeOscuro : null,
          fondoEncima: esActivo ? verdeOscuro : Colors.white,
          color: esActivo ? Colors.white : texto,
          peso: esActivo ? 600 : 400,
          alineacion: Alignment.centerLeft,
          relleno: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        onPressed: () => context.go(item.$2),
        child: Row(
          children: [
            Icon(item.$3, size: 20),
            const SizedBox(width: 12),
            Flexible(child: Text(item.$1)),
          ],
        ),
      ),
    );
  }
}

class _Conexion extends StatefulWidget {
  const _Conexion({required this.cliente});
  final Cliente cliente;
  @override
  State<_Conexion> createState() => _ConexionState();
}

// Ayuda para desarrollo: muestra si el backend responde.
class _ConexionState extends State<_Conexion> {
  // Petición directa, sin sesión: no debe tocar la sesión ni su renovación.
  late final estado = widget.cliente.httpCliente
      .get(Uri.parse('${Uri.parse(widget.cliente.base).origin}/openapi.json'))
      .then(
        (r) =>
            r.statusCode == 200 ? 'Backend conectado' : 'Backend sin conexión',
        onError: (_) => 'Backend sin conexión',
      );
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: estado,
    builder: (_, s) => Semantics(
      liveRegion: true,
      child: Text(
        s.data ?? 'Comprobando el backend…',
        style: letra(tamano: 15, color: textoSuave),
      ),
    ),
  );
}

/// Comuna o barrio donde busca el vecino. Solo informa: se edita en Perfil.
/// Usa el perfil compartido, así que cambia en cuanto se guarda.
class _Zona extends StatefulWidget {
  const _Zona({
    super.key,
    required this.perfil,
    required this.maximo,
    this.separada = false,
  });
  final PerfilVecino perfil;
  final double maximo;
  final bool separada;
  @override
  State<_Zona> createState() => _ZonaState();
}

class _ZonaState extends State<_Zona> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.perfil.cargar());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.perfil,
    builder: (_, _) {
      final estilo = letra(tamano: 15, color: textoSuave);
      final p = widget.perfil.perfil;
      if (p == null && widget.perfil.error != null) {
        return Text('No se pudo cargar la zona de búsqueda.', style: estilo);
      }
      if (p == null) return const SizedBox.shrink();
      final texto = zona(barrio: p.barrio, comuna: p.comuna);
      final fila = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maximo),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Lucide.mapPin, size: 18, color: textoSuave),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                semanticsLabel: 'Zona de búsqueda: $texto',
                style: estilo,
              ),
            ),
          ],
        ),
      );
      if (!widget.separada) return fila;
      // Junto al menú, una línea la separa de las opciones que sí se pulsan.
      return Container(
        padding: const EdgeInsets.only(left: 24),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: borde)),
        ),
        child: fila,
      );
    },
  );
}
