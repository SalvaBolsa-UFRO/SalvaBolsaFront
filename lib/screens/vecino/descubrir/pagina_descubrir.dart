import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/rutas.dart';
import '../../../app/tema.dart';
import '../../../models/plantilla.dart';
import '../../../models/bolsa_cercana.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/descubrir.dart';
import '../../../services/plataforma.dart';
import '../../../services/ubicacion/recordada.dart';
import '../../../services/ubicacion/ubicacion.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import 'filtros.dart';
import 'tarjeta_bolsa.dart';

/// Cada cuánto se vuelve a pedir la lista mientras la página está a la
/// vista (RNF-06: disponibilidad al día en 30 s o menos).
const refresco = Duration(seconds: 30);

/// Descubrir (RF-16, RF-17 y RF-18): bolsas cercanas por ubicación o
/// comuna, con búsqueda, categorías y páginas. Pública.
class PaginaDescubrir extends StatefulWidget {
  const PaginaDescubrir({
    super.key,
    required this.cliente,
    required this.filtros,
    required this.rol,
    required this.token,
  });
  final Cliente cliente;
  final FiltrosDescubrir filtros;

  /// Cuenta abierta; con otra cuenta o sin ella, se vuelve a pedir.
  final String? rol, token;
  @override
  State<PaginaDescubrir> createState() => _PaginaDescubrirState();
}

class _PaginaDescubrirState extends State<PaginaDescubrir> {
  final buscador = TextEditingController();
  final resultados = FocusNode(debugLabel: 'Resultados', skipTraversal: true);
  late final AppLifecycleListener ciclo;
  Posicion? posicion;
  bool ubicando = false, sinPermiso = false, cargando = false;
  PaginaCercanas? datos;
  ErrorApi? error;
  int intento = 0, turno = 0;
  Timer? espera, cierre, periodico;

  /// Último texto que esta página escribió en la dirección.
  String escrito = '';

  bool get esVecino => widget.rol == 'VECINO';
  FiltrosDescubrir get filtros => widget.filtros;

  /// Orden de la SRS: ubicación, comuna del perfil y, si no hay, una
  /// comuna elegida.
  bool get tieneOrigen =>
      posicion != null || esVecino || filtros.comuna != null;

  @override
  void initState() {
    super.initState();
    buscador.text = escrito = filtros.texto;
    ciclo = AppLifecycleListener(onShow: () => cargar(silencioso: true));
    periodico = Timer.periodic(refresco, (_) {
      if (const {
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      }.contains(WidgetsBinding.instance.lifecycleState)) {
        return;
      }
      cargar(silencioso: true);
    });
    // Una comuna en la dirección es una elección: no se pide la ubicación.
    if (esVecino || filtros.comuna == null) {
      ubicar();
    } else {
      // La comuna elegida manda también en el detalle de cada bolsa.
      UbicacionRecordada.descartar();
      cargar();
    }
  }

  @override
  void didUpdateWidget(PaginaDescubrir anterior) {
    super.didUpdateWidget(anterior);
    // El texto cambió desde fuera (Quitar filtros, volver atrás).
    if (filtros.texto != escrito) {
      espera?.cancel();
      buscador.text = escrito = filtros.texto;
    }
    if (anterior.token != widget.token) {
      // Otra cuenta: la ubicación pedida sigue sirviendo, pero no los datos.
      datos = null;
      cargar();
    } else if (anterior.filtros != filtros) {
      cargar();
    }
  }

  @override
  void dispose() {
    intento++;
    turno++;
    espera?.cancel();
    cierre?.cancel();
    periodico?.cancel();
    ciclo.dispose();
    buscador.dispose();
    resultados.dispose();
    super.dispose();
  }

  Future<void> ubicar() async {
    final mio = ++intento;
    setState(() {
      ubicando = true;
      sinPermiso = false;
    });
    final encontrada = await obtenerPosicion();
    if (!mounted || mio != intento) return;
    // El detalle de una bolsa mide la distancia desde el mismo punto.
    if (encontrada != null) UbicacionRecordada.recordar(encontrada);
    setState(() {
      posicion = encontrada;
      sinPermiso = encontrada == null;
      ubicando = false;
    });
    cargar();
  }

  /// Deja de usar la ubicación y, si hay una pregunta abierta, no espera
  /// su respuesta.
  void dejarUbicacion({bool recargar = true}) {
    intento++;
    UbicacionRecordada.descartar();
    setState(() {
      ubicando = false;
      posicion = null;
    });
    if (recargar) cargar();
  }

  // Si se pide dos veces seguidas, solo cuenta la última respuesta.
  // En silencio (refresco), un error no tapa la lista que ya se ve.
  Future<void> cargar({bool silencioso = false}) async {
    if (!mounted || ubicando || !tieneOrigen) return;
    if (silencioso && (cargando || error != null)) return;
    final mio = ++turno;
    cierre?.cancel();
    setState(() {
      cargando = true;
      if (!silencioso) error = null;
    });
    try {
      final pagina = await widget.cliente.listarCercanas(
        Busqueda(
          posicion: posicion,
          comuna: esVecino ? null : filtros.comuna,
          texto: filtros.texto,
          categorias: filtros.categorias,
          pagina: filtros.pagina,
        ),
      );
      if (!mounted || mio != turno) return;
      setState(() {
        datos = pagina;
        error = null;
      });
      // Al terminar el horario de una bolsa se pide la lista otra vez para
      // que no siga a la vista.
      final falta = proximoCierre(pagina);
      if (falta != null) {
        const dia = Duration(days: 1);
        cierre = Timer(
          falta < dia ? falta : dia,
          () => cargar(silencioso: true),
        );
      }
    } catch (fallo) {
      if (mounted && mio == turno && !silencioso) {
        setState(() => error = comoErrorApi(fallo));
      }
    } finally {
      if (mounted && mio == turno) setState(() => cargando = false);
    }
  }

  void ir(FiltrosDescubrir nuevos, {bool historial = true}) {
    final destino = Uri(
      path: descubrir,
      queryParameters: nuevos.escribir().isEmpty ? null : nuevos.escribir(),
    ).toString();
    if (historial) {
      context.go(destino);
    } else {
      // Al escribir no se llena el historial con cada pausa.
      Router.neglect(context, () => context.go(destino));
    }
  }

  void elegirComuna(String comuna) {
    dejarUbicacion(recargar: false);
    ir(filtros.cambiar(comuna: () => comuna.isEmpty ? null : comuna));
    // Misma comuna en la dirección: la dirección no cambia, se recarga aquí.
    if ((comuna.isEmpty ? null : comuna) == filtros.comuna) cargar();
  }

  void marcar(String categoria) {
    final elegidas = filtros.categorias;
    ir(
      filtros.cambiar(
        categorias: elegidas.contains(categoria)
            ? [
                for (final c in elegidas)
                  if (c != categoria) c,
              ]
            : [...elegidas, categoria],
      ),
    );
  }

  // Filtra mientras se escribe, con una pausa breve para no consultar por
  // cada letra.
  void escribir(String _) {
    espera?.cancel();
    espera = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      escrito = buscador.text.trim();
      if (escrito != filtros.texto) {
        ir(filtros.cambiar(texto: escrito), historial: false);
      }
    });
  }

  void limpiar() {
    espera?.cancel();
    buscador.text = escrito = '';
    ir(filtros.cambiar(texto: '', categorias: const []));
  }

  // Al pasar de página, el teclado y el lector siguen desde los resultados.
  void irPagina(int pagina) {
    ir(filtros.cambiar(pagina: pagina));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      resultados.requestFocus();
      final destino = resultados.context;
      if (destino != null) Scrollable.ensureVisible(destino);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (TituloPantalla.de(context) == null)
        Titulo('Descubre bolsas cerca de ti', tamano: tamanoTitulo(context)),
      const Bajada(
        'Comida de locales de Temuco y Padre Las Casas. '
        'Las más cercanas primero.',
      ),
      const SizedBox(height: 28),
      _ubicacion(),
      if (tieneOrigen && !ubicando) ...[
        const SizedBox(height: 28),
        _filtros(),
        const SizedBox(height: 28),
        Focus(focusNode: resultados, child: _resultados()),
      ],
    ],
  );

  String _estadoUbicacion() {
    final fallo = sinPermiso ? 'No pudimos usar tu ubicación. ' : '';
    if (ubicando) {
      return Plataforma.movil
          ? 'Buscando tu ubicación. Tu teléfono puede pedirte permiso.'
          : 'Buscando tu ubicación. Tu navegador puede pedirte permiso.';
    }
    if (!tieneOrigen) {
      return '${fallo}Elige una comuna para ver bolsas cercanas.';
    }
    if (posicion != null) return 'Distancias desde tu ubicación.';
    return fallo +
        (esVecino
            ? 'Distancias aproximadas, según la comuna de tu perfil.'
            : 'Distancias aproximadas, según la comuna elegida.');
  }

  Widget _ubicacion() {
    final opciones = <Widget>[
      if (!esVecino)
        MergeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Comuna', style: letra()),
              const SizedBox(width: 12),
              Flexible(
                child: SizedBox(
                  width: 230,
                  child: CampoLista<String>(
                    // Se reconstruye si la comuna cambia desde fuera.
                    key: ValueKey(posicion == null ? filtros.comuna : ''),
                    valor: posicion == null ? filtros.comuna ?? '' : '',
                    opciones: const {'': 'Elige una comuna', ...comunas},
                    alCambiar: elegirComuna,
                  ),
                ),
              ),
            ],
          ),
        )
      else if (ubicando || posicion != null)
        Boton(
          'Usar la comuna de mi perfil',
          variante: Variante.claro,
          alPulsar: dejarUbicacion,
        ),
      if (posicion == null && !ubicando)
        Boton(
          'Usar mi ubicación',
          icono: Lucide.locateFixed,
          variante: Variante.claro,
          alPulsar: ubicar,
        ),
    ];
    return Semantics(
      container: true,
      label: 'Tu ubicación',
      explicitChildNodes: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: arena,
          borderRadius: BorderRadius.circular(radio),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 24,
          runSpacing: 16,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Lucide.mapPin, size: 20, color: verdeOscuro),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_estadoUbicacion(), style: letra(alto: 1.6)),
                    ),
                  ),
                ],
              ),
            ),
            if (opciones.isNotEmpty)
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: opciones,
              ),
          ],
        ),
      ),
    );
  }

  Widget _filtros() {
    OutlineInputBorder linea(Color color, double ancho) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radio),
      borderSide: BorderSide(color: color, width: ancho),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Campo(
            nombre: 'Buscar comercio',
            child: TextField(
              controller: buscador,
              onChanged: escribir,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [
                LengthLimitingTextInputFormatter(largoBusqueda),
              ],
              style: letra(color: texto, alto: 1.5),
              cursorColor: verdeOscuro,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                hintText: 'Nombre del comercio o categoría',
                hintStyle: letra(color: textoSuave, alto: 1.5),
                prefixIcon: const ExcludeSemantics(
                  child: Icon(Lucide.search, size: 20, color: textoSuave),
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 44),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                border: linea(textoSuave, 1),
                enabledBorder: linea(textoSuave, 1),
                focusedBorder: linea(cafe, 3),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Semantics(
          container: true,
          label: 'Filtrar por categoría',
          explicitChildNodes: true,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final MapEntry(:key, :value) in categorias.entries)
                _Categoria(
                  value,
                  marcada: filtros.categorias.contains(key),
                  alPulsar: () => marcar(key),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _resultados() {
    final error = this.error;
    if (error?.codigo == 'FUERA_DE_ZONA_PILOTO') {
      return _Vacio(
        icono: Lucide.mapPin,
        titulo: error!.mensaje,
        detalle: esVecino
            ? null
            : 'Elige una de estas comunas para ver sus bolsas.',
        acciones: [
          if (esVecino)
            Boton('Usar la comuna de mi perfil', alPulsar: dejarUbicacion)
          else
            for (final MapEntry(:key, :value) in comunas.entries)
              Boton(
                'Ver $value',
                variante: Variante.claro,
                alPulsar: () => elegirComuna(key),
              ),
        ],
      );
    }
    // Mientras se filtra, la lista anterior sigue a la vista para que la
    // página no salte.
    final pagina = datos;
    return EstadoCarga(
      cargando: cargando && pagina == null,
      error: error,
      reintentar: cargar,
      child: pagina == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    cuantasOfertas(pagina.totalItems),
                    style: letra(color: textoSuave),
                  ),
                ),
                const SizedBox(height: 16),
                if (pagina.items.isNotEmpty)
                  _Tarjetas(
                    pagina.items,
                    cliente: widget.cliente,
                    rol: widget.rol,
                    filtros: filtros,
                  )
                else
                  _vacio(pagina),
                if (pagina.items.isNotEmpty && pagina.totalPaginas > 1)
                  _Paginas(
                    pagina: filtros.pagina,
                    total: pagina.totalPaginas,
                    ir: irPagina,
                  ),
              ],
            ),
    );
  }

  Widget _vacio(PaginaCercanas pagina) {
    if (pagina.totalItems > 0) {
      return _Vacio(
        icono: Lucide.shoppingBag,
        titulo: 'No hay ofertas en esta página',
        acciones: [
          Boton(
            'Ir a la primera página',
            variante: Variante.claro,
            alPulsar: () => ir(filtros.cambiar()),
          ),
        ],
      );
    }
    if (filtros.hayFiltros) {
      return _Vacio(
        icono: Lucide.shoppingBag,
        titulo: 'Ninguna oferta coincide',
        detalle: 'Prueba con otro comercio o quita los filtros.',
        acciones: [
          Boton('Quitar filtros', variante: Variante.claro, alPulsar: limpiar),
        ],
      );
    }
    // IU-08: la lista vacía sugiere qué hacer. Quien eligió una comuna
    // puede mirar la otra; si no, volver a buscar.
    final otra = !esVecino && posicion == null
        ? comunas.keys.firstWhere((c) => c != filtros.comuna)
        : null;
    return _Vacio(
      icono: Lucide.shoppingBag,
      titulo: 'No hay bolsas disponibles ahora',
      detalle:
          'Los locales publican durante el día. Vuelve a revisar más tarde.',
      acciones: [
        if (otra != null)
          Boton(
            'Ver bolsas en ${comunas[otra]}',
            variante: Variante.claro,
            alPulsar: () => elegirComuna(otra),
          ),
        Boton(
          'Volver a buscar',
          icono: Lucide.refreshCw,
          variante: Variante.claro,
          alPulsar: cargando ? null : cargar,
        ),
      ],
    );
  }
}

/// Botón de filtro que queda marcado en verde.
class _Categoria extends StatelessWidget {
  const _Categoria(
    this.nombre, {
    required this.marcada,
    required this.alPulsar,
  });
  final String nombre;
  final bool marcada;
  final VoidCallback alPulsar;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      checked: marcada,
      child: TextButton(
        style: estiloBoton(
          fondo: marcada ? verde : Colors.white,
          fondoEncima: marcada ? verde : arena,
          color: marcada ? Colors.white : texto,
          linea: marcada ? verde : borde,
          peso: marcada ? 650 : 400,
          alto: 44,
          radioBorde: 999,
          relleno: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        ),
        onPressed: alPulsar,
        child: Text(nombre),
      ),
    ),
  );
}

/// Lista vacía con su mensaje y lo que se puede hacer.
class _Vacio extends StatelessWidget {
  const _Vacio({
    required this.icono,
    required this.titulo,
    this.detalle,
    this.acciones = const [],
  });
  final IconData icono;
  final String titulo;
  final String? detalle;
  final List<Widget> acciones;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
    decoration: BoxDecoration(
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      children: [
        Icon(icono, size: 36, color: verde),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Titulo(
            titulo,
            tamano: 24,
            nivel: 2,
            alineacion: TextAlign.center,
          ),
        ),
        if (detalle != null) ...[
          const SizedBox(height: 16),
          Text(
            detalle!,
            textAlign: TextAlign.center,
            style: letra(color: textoSuave, alto: 1.6),
          ),
        ],
        if (acciones.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: acciones,
          ),
        ],
      ],
    ),
  );
}

/// Tarjetas en columnas de al menos 320 px; las de una fila miden lo mismo.
class _Tarjetas extends StatelessWidget {
  const _Tarjetas(
    this.lista, {
    required this.cliente,
    required this.rol,
    required this.filtros,
  });
  final Cliente cliente;
  final FiltrosDescubrir filtros;
  final String? rol;
  final List<BolsaCercana> lista;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, medidas) {
      const minimo = 320.0, espacio = 24.0;
      final columnas = ((medidas.maxWidth + espacio) / (minimo + espacio))
          .floor()
          .clamp(1, 99);
      final ancho = (medidas.maxWidth - espacio * (columnas - 1)) / columnas;
      final filas = [
        for (var i = 0; i < lista.length; i += columnas)
          lista.sublist(i, (i + columnas).clamp(0, lista.length)),
      ];
      return Column(
        children: [
          for (final (n, fila) in filas.indexed) ...[
            if (n > 0) const SizedBox(height: espacio),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, b) in fila.indexed) ...[
                    if (i > 0) const SizedBox(width: espacio),
                    SizedBox(
                      width: ancho,
                      child: TarjetaBolsa(
                        b,
                        key: ValueKey(b.publicacionId),
                        cliente: cliente,
                        rol: rol,
                        consulta: filtros.escribir(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Anterior, "Página 2 de 3" y Siguiente.
class _Paginas extends StatelessWidget {
  const _Paginas({required this.pagina, required this.total, required this.ir});
  final int pagina, total;
  final ValueChanged<int> ir;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 32),
    child: Semantics(
      container: true,
      label: 'Páginas',
      explicitChildNodes: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 12,
        children: [
          if (pagina > 1)
            Boton(
              'Anterior',
              variante: Variante.claro,
              alPulsar: () => ir(pagina - 1),
            ),
          Text('Página $pagina de $total', style: letra()),
          if (pagina < total)
            Boton(
              'Siguiente',
              variante: Variante.claro,
              alPulsar: () => ir(pagina + 1),
            ),
        ],
      ),
    ),
  );
}
