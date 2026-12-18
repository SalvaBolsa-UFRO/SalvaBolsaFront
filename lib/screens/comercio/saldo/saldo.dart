import 'dart:async';

import 'package:clock/clock.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/finanzas.dart';
import '../../../services/cliente.dart';
import '../../../services/finanzas.dart';
import '../../../services/formato.dart';
import '../../../services/idempotencia.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/paginacion.dart';
import '../../../widgets/piezas.dart';
import '../piezas_dinero.dart';

const rutaSaldo = '/comercio/saldo', rutaLocal = '/comercio/local';

/// Filtros de los movimientos (#45): tipo y días "AAAA-MM-DD" incluidos.
class FiltroMovimientos {
  const FiltroMovimientos({this.tipo, this.desde, this.hasta});
  final String? tipo, desde, hasta;

  /// Desde la dirección. Se descarta lo que no sirve: un tipo
  /// desconocido, una fecha que no existe o un "hasta" antes de "desde".
  factory FiltroMovimientos.leer(Map<String, String> consulta) {
    String? dia(String? texto) =>
        texto != null && lunesDe(texto) != null ? texto : null;
    final tipo = consulta['tipo'];
    final desde = dia(consulta['desde']);
    var hasta = dia(consulta['hasta']);
    if (desde != null && hasta != null && hasta.compareTo(desde) < 0) {
      hasta = null;
    }
    return FiltroMovimientos(
      tipo: tiposMovimiento.containsKey(tipo) ? tipo : null,
      desde: desde,
      hasta: hasta,
    );
  }

  bool get vacio => tipo == null && desde == null && hasta == null;

  Map<String, String> escribir() => {
    'tipo': ?tipo,
    'desde': ?desde,
    'hasta': ?hasta,
  };

  @override
  bool operator ==(Object other) =>
      other is FiltroMovimientos &&
      other.tipo == tipo &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode => Object.hash(tipo, desde, hasta);
}

/// Saldo con las páginas de retiros y de movimientos (desde 0) y los
/// filtros de movimientos. En la dirección las páginas se cuentan desde 1:
/// "?pagina=2&movimientos=3&tipo=VENTA".
String rutaSaldoEn({
  int retiros = 0,
  int movimientos = 0,
  FiltroMovimientos filtro = const FiltroMovimientos(),
}) => Uri(
  path: rutaSaldo,
  queryParameters: {
    if (retiros > 0) 'pagina': '${retiros + 1}',
    if (movimientos > 0) 'movimientos': '${movimientos + 1}',
    ...filtro.escribir(),
  },
).toString().replaceFirst(RegExp(r'\?$'), '');

/// "2026-12-04" → fecha del calendario, y al revés.
DateTime _fecha(String dia) {
  final d = DateTime.parse('${dia}T00:00:00Z');
  return DateTime(d.year, d.month, d.day);
}

String _texto(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

String rutaRetiroFondos(String id) =>
    '$rutaSaldo/retiros/${Uri.encodeComponent(id)}';

/// Umbral de la SRS (RF-15) mientras no llegue el del backend.
const umbralPorDefecto = 5000;

/// Mensaje de un saldo que no se pudo leer.
String mensajeSaldo(ErrorApi e) => e.estado == 404
    ? 'No pudimos mostrar tu saldo en este momento.'
    : e.mensaje;

/// Por qué no se puede retirar, o null si se puede (RF-15 A1, A2 y A4).
String? motivoSinRetiro(Saldo s) {
  if (s.retiroHabilitado) return null;
  if (s.enTransferencia > 0) return 'Ya tienes un retiro de fondos en curso.';
  if (s.cuentaAbono == null) {
    return 'Registra una cuenta de abono en Perfil del local para retirar.';
  }
  if (s.disponible < s.umbralRetiro) {
    return 'Necesitas al menos ${pesos(s.umbralRetiro)} disponibles para '
        'retirar fondos.';
  }
  return 'Por ahora no puedes retirar fondos.';
}

/// Saldo y retiro de fondos (RF-14, RF-15 y P-25).
class PaginaSaldo extends StatefulWidget {
  const PaginaSaldo({
    super.key,
    required this.cliente,
    required this.avisos,
    this.pagina = 0,
    this.paginaMovimientos = 0,
    this.filtro = const FiltroMovimientos(),
  });
  final Cliente cliente;
  final Avisos avisos;

  /// Páginas de retiros y de movimientos, desde 0.
  final int pagina, paginaMovimientos;
  final FiltroMovimientos filtro;
  @override
  State<PaginaSaldo> createState() => _PaginaSaldoState();
}

class _PaginaSaldoState extends State<PaginaSaldo> {
  Saldo? saldo;
  PaginaRetirosFondos? retiros;
  PaginaMovimientos? movimientos;
  ErrorApi? errorSaldo, errorRetiros, errorMovimientos;
  bool cargandoSaldo = true, cargandoRetiros = true, cargandoMovimientos = true;
  bool confirmando = false, enviando = false;
  String? errorRetiro, clave;
  Timer? reloj;

  @override
  void initState() {
    super.initState();
    cargar();
    // RNF-06: el saldo se actualiza cada 30 s mientras la vista está abierta.
    reloj = Timer.periodic(
      const Duration(seconds: 30),
      (_) => cargar(silencioso: true),
    );
  }

  @override
  void didUpdateWidget(PaginaSaldo anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.pagina != widget.pagina) cargarRetiros();
    if (anterior.paginaMovimientos != widget.paginaMovimientos ||
        anterior.filtro != widget.filtro) {
      cargarMovimientos();
    }
  }

  Future<void> cargar({bool silencioso = false}) => Future.wait([
    cargarSaldo(silencioso),
    cargarRetiros(silencioso),
    cargarMovimientos(silencioso),
  ]);

  Future<void> cargarMovimientos([bool silencioso = false]) async {
    final pagina = widget.paginaMovimientos;
    final filtro = widget.filtro;
    bool vigente() =>
        pagina == widget.paginaMovimientos && filtro == widget.filtro;
    if (!silencioso) {
      setState(() {
        cargandoMovimientos = true;
        errorMovimientos = null;
      });
    }
    try {
      final datos = await widget.cliente.listarMovimientos(
        pagina: pagina,
        tipo: filtro.tipo,
        desde: filtro.desde,
        hasta: filtro.hasta,
      );
      if (mounted && vigente()) {
        setState(() {
          movimientos = datos;
          errorMovimientos = null;
        });
      }
    } catch (fallo) {
      if (mounted && vigente() && (!silencioso || movimientos == null)) {
        setState(() => errorMovimientos = comoErrorApi(fallo));
      }
    } finally {
      if (mounted && vigente()) setState(() => cargandoMovimientos = false);
    }
  }

  Future<void> cargarSaldo([bool silencioso = false]) async {
    if (!silencioso) {
      setState(() {
        cargandoSaldo = true;
        errorSaldo = null;
      });
    }
    try {
      final datos = await widget.cliente.obtenerSaldo();
      if (mounted) {
        setState(() {
          saldo = datos;
          errorSaldo = null;
        });
      }
    } catch (fallo) {
      if (mounted && (!silencioso || saldo == null)) {
        setState(() => errorSaldo = comoErrorApi(fallo));
      }
    } finally {
      if (mounted) setState(() => cargandoSaldo = false);
    }
  }

  Future<void> cargarRetiros([bool silencioso = false]) async {
    final pagina = widget.pagina;
    if (!silencioso) {
      setState(() {
        cargandoRetiros = true;
        errorRetiros = null;
      });
    }
    try {
      final datos = await widget.cliente.listarRetirosFondos(pagina: pagina);
      if (mounted && pagina == widget.pagina) {
        setState(() {
          retiros = datos;
          errorRetiros = null;
        });
      }
    } catch (fallo) {
      if (mounted && (!silencioso || retiros == null)) {
        setState(() => errorRetiros = comoErrorApi(fallo));
      }
    } finally {
      if (mounted) setState(() => cargandoRetiros = false);
    }
  }

  void abrirConfirmacion() => setState(() {
    confirmando = true;
    errorRetiro = null;
    clave = claveIdempotencia();
  });

  void cancelar() => setState(() {
    confirmando = false;
    clave = null;
  });

  Future<void> retirar() async {
    if (enviando || clave == null) return;
    setState(() {
      enviando = true;
      errorRetiro = null;
    });
    try {
      final r = await widget.cliente.solicitarRetiroFondos(clave!);
      if (!mounted) return;
      setState(() {
        confirmando = false;
        clave = null;
      });
      widget.avisos.mostrar(
        rutaSaldo,
        'Pediste retirar ${pesos(r.monto)} a '
        '${r.cuentaDestino.resumen}. Queda en transferencia.',
      );
      await cargar();
    } catch (fallo) {
      if (!mounted) return;
      final e = comoErrorApi(fallo);
      setState(() {
        errorRetiro = e.mensaje;
        // Sin conexión se reintenta con la misma clave: si el servidor ya
        // la recibió, no se crea una segunda solicitud.
        if (e.estado != 0) {
          confirmando = false;
          clave = null;
        }
        if (e.codigo == 'SIN_CUENTA_ABONO') {
          errorRetiro = 'Registra una cuenta de abono en Perfil del local.';
        }
      });
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Titulo('Saldo y retiro de fondos', tamano: tamanoTitulo(context)),
      const Bajada(
        'El dinero de tus ventas. Se actualiza cada 30 segundos mientras '
        'tienes esta página abierta.',
      ),
      const SizedBox(height: 32),
      EstadoCarga(
        cargando: cargandoSaldo && saldo == null,
        error: errorSaldo == null
            ? null
            : ErrorApi(errorSaldo!.estado, '', mensajeSaldo(errorSaldo!)),
        reintentar: cargarSaldo,
        child: saldo == null ? const SizedBox.shrink() : _cifras(saldo!),
      ),
      const SizedBox(height: 32),
      _retirar(),
      const SizedBox(height: 40),
      Titulo('Retiros de fondos', tamano: 24, nivel: 2),
      const SizedBox(height: 20),
      EstadoCarga(
        cargando: cargandoRetiros && retiros == null,
        error: errorRetiros,
        reintentar: cargarRetiros,
        child: retiros == null ? const SizedBox.shrink() : _historial(),
      ),
      const SizedBox(height: 40),
      Titulo('Movimientos', tamano: 24, nivel: 2),
      const SizedBox(height: 8),
      Text(
        'Del más reciente al más antiguo.',
        style: letra(color: textoSuave, alto: 1.6),
      ),
      const SizedBox(height: 20),
      _filtros(),
      const SizedBox(height: 24),
      EstadoCarga(
        cargando: cargandoMovimientos && movimientos == null,
        error: errorMovimientos,
        reintentar: cargarMovimientos,
        child: movimientos == null ? const SizedBox.shrink() : _movimientos(),
      ),
    ],
  );

  /// Cambia los filtros y vuelve a la primera página de movimientos.
  void filtrar(FiltroMovimientos filtro) =>
      context.go(rutaSaldoEn(retiros: widget.pagina, filtro: filtro));

  Widget _filtros() {
    final f = widget.filtro;
    final hoy = _fecha(fechaChile(clock.now()));
    final primera = DateTime(hoy.year - 2, hoy.month, hoy.day);
    Widget campo(String nombre, Widget child) => SizedBox(
      width: 260,
      child: Campo(nombre: nombre, child: child),
    );
    return Wrap(
      spacing: 20,
      runSpacing: 16,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        campo(
          'Tipo',
          CampoLista<String>(
            valor: f.tipo ?? '',
            opciones: const {'': 'Todos', ...tiposMovimiento},
            alCambiar: (tipo) => filtrar(
              FiltroMovimientos(
                tipo: tipo.isEmpty ? null : tipo,
                desde: f.desde,
                hasta: f.hasta,
              ),
            ),
          ),
        ),
        campo(
          'Desde',
          CampoFecha(
            texto: f.desde == null ? 'Cualquier fecha' : diaEscrito(f.desde!)!,
            titulo: 'Movimientos desde',
            valor: f.desde == null ? null : _fecha(f.desde!),
            primera: primera,
            // "Hasta" no puede quedar antes de "desde".
            ultima: f.hasta == null ? hoy : _fecha(f.hasta!),
            alCambiar: (d) => filtrar(
              FiltroMovimientos(tipo: f.tipo, desde: _texto(d), hasta: f.hasta),
            ),
          ),
        ),
        campo(
          'Hasta',
          CampoFecha(
            texto: f.hasta == null ? 'Cualquier fecha' : diaEscrito(f.hasta!)!,
            titulo: 'Movimientos hasta',
            valor: f.hasta == null ? null : _fecha(f.hasta!),
            primera: f.desde == null ? primera : _fecha(f.desde!),
            ultima: hoy,
            alCambiar: (d) => filtrar(
              FiltroMovimientos(tipo: f.tipo, desde: f.desde, hasta: _texto(d)),
            ),
          ),
        ),
        if (!f.vacio)
          Boton(
            'Quitar filtros',
            icono: Lucide.x,
            variante: Variante.claro,
            alPulsar: () => filtrar(const FiltroMovimientos()),
          ),
      ],
    );
  }

  Widget _movimientos() {
    final m = movimientos!;
    if (m.items.isEmpty) {
      return Text(
        !widget.filtro.vacio
            ? 'No hay movimientos con estos filtros.'
            : widget.paginaMovimientos == 0
            ? 'Aún no tienes movimientos. Aparecen cuando vendes bolsas.'
            : 'No hay movimientos en esta página.',
        style: letra(color: textoSuave, alto: 1.6),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final mov in m.items) ...[
          FilaMovimiento(mov),
          const SizedBox(height: 12),
        ],
        Paginacion(
          pagina: widget.paginaMovimientos + 1,
          total: m.totalPaginas,
          ir: (p) => rutaSaldoEn(
            retiros: widget.pagina,
            movimientos: p - 1,
            filtro: widget.filtro,
          ),
        ),
      ],
    );
  }

  Widget _cifras(Saldo s) => CuadriculaCifras([
    Cifra(
      'Disponible',
      pesos(s.disponible),
      'Puedes retirarlo a tu cuenta.',
      oscura: true,
    ),
    Cifra(
      'En custodia',
      pesos(s.enCustodia),
      'Pedidos pagados que aún no se retiran.',
    ),
    if (s.enTransferencia > 0)
      Cifra(
        'En transferencia',
        pesos(s.enTransferencia),
        'Retiro pedido que aún no llega a tu cuenta.',
      ),
    Cifra(
      'Total transferido',
      pesos(s.totalTransferido),
      'Ya llegó a tu cuenta.',
    ),
  ]);

  Widget _retirar() {
    final s = saldo;
    final umbral = s?.umbralRetiro ?? umbralPorDefecto;
    final motivo = s == null ? null : motivoSinRetiro(s);
    final sinCuenta =
        (s != null && s.cuentaAbono == null && s.enTransferencia == 0) ||
        errorRetiro == 'Registra una cuenta de abono en Perfil del local.';
    return TarjetaSeccion(
      titulo: 'Retirar fondos',
      children: [
        Text(
          'Se transfiere el 100 % de tu saldo disponible a tu cuenta de '
          'abono. Necesitas al menos ${pesos(umbral)} disponibles.',
          style: letra(alto: 1.6),
        ),
        const SizedBox(height: 20),
        if (confirmando) ...[
          Dato('Monto', [
            s == null ? 'Todo tu saldo disponible' : pesos(s.disponible),
          ]),
          if (s?.cuentaAbono case final c?)
            Dato('Cuenta de destino', [c.titular, '${c.banco} · ${c.resumen}']),
          MensajeError(errorRetiro),
          const SizedBox(height: 8),
          Acciones(
            children: [
              Boton(
                enviando ? 'Enviando…' : 'Confirmar retiro',
                alPulsar: enviando ? null : retirar,
              ),
              Boton(
                'Cancelar',
                variante: Variante.claro,
                alPulsar: enviando ? null : cancelar,
              ),
            ],
          ),
        ] else ...[
          if (motivo != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(motivo, style: letra(color: cafe, peso: 550)),
            ),
            const SizedBox(height: 16),
          ],
          if (errorRetiro != null) ...[
            MensajeError(errorRetiro),
            const SizedBox(height: 16),
          ],
          Acciones(
            children: [
              Boton(
                'Retirar fondos',
                icono: Lucide.wallet,
                alPulsar: motivo == null ? abrirConfirmacion : null,
              ),
              if (sinCuenta)
                Boton(
                  'Ir a Perfil del local',
                  icono: Lucide.store,
                  variante: Variante.claro,
                  alPulsar: () => context.go(rutaLocal),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _historial() {
    final r = retiros!;
    if (r.items.isEmpty) {
      return Text(
        widget.pagina == 0
            ? 'Aún no has retirado fondos. Cuando tengas '
                  '${pesos(saldo?.umbralRetiro ?? umbralPorDefecto)} '
                  'disponibles, usa «Retirar fondos».'
            : 'No hay retiros en esta página.',
        style: letra(color: textoSuave, alto: 1.6),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final retiro in r.items) ...[
          _FilaRetiro(retiro),
          const SizedBox(height: 16),
        ],
        Paginacion(
          pagina: widget.pagina + 1,
          total: r.totalPaginas,
          ir: (p) => rutaSaldoEn(
            retiros: p - 1,
            movimientos: widget.paginaMovimientos,
            filtro: widget.filtro,
          ),
        ),
      ],
    );
  }
}

class _FilaRetiro extends StatelessWidget {
  const _FilaRetiro(this.r);
  final RetiroFondos r;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(maxWidth: 780),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radio),
    ),
    child: Wrap(
      spacing: 20,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    pesos(r.monto),
                    style: letra(tamano: 20, peso: 650, color: verdeOscuro),
                  ),
                  Insignia(
                    estadosRetiroFondos[r.estado] ?? r.estado,
                    alerta: r.estado == 'FALLIDO_REVERTIDO',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pedido el ${fechaHora(r.solicitadoEn)} · '
                '${r.cuentaDestino.resumen}',
                style: letra(tamano: 15, color: textoSuave, alto: 1.5),
              ),
            ],
          ),
        ),
        Boton(
          'Ver detalle',
          etiqueta: 'Ver detalle del retiro de ${pesos(r.monto)}',
          variante: Variante.claro,
          alPulsar: () => context.go(rutaRetiroFondos(r.retiroFondosId)),
        ),
      ],
    ),
  );
}

/// Un movimiento: tipo, fecha, pedido, monto con signo y estado de fondos.
class FilaMovimiento extends StatelessWidget {
  const FilaMovimiento(this.m, {super.key});
  final Movimiento m;
  @override
  Widget build(BuildContext context) {
    final entra = m.monto >= 0;
    return MergeSemantics(
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 780),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: borde),
          borderRadius: BorderRadius.circular(radio),
        ),
        child: Wrap(
          spacing: 20,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tiposMovimiento[m.tipo] ?? m.tipo,
                  style: letra(peso: 600, alto: 1.5),
                ),
                Text(
                  [
                    fechaHora(m.fecha),
                    if (m.numeroPedido case final n?) 'Pedido $n',
                  ].join(' · '),
                  style: letra(tamano: 15, color: textoSuave, alto: 1.5),
                ),
              ],
            ),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  entra ? '+${pesos(m.monto)}' : pesos(m.monto),
                  style: letra(
                    tamano: 18,
                    peso: 650,
                    color: entra ? verdeOscuro : cafe,
                  ),
                ),
                Insignia(
                  estadosFondos[m.estadoFondos] ?? m.estadoFondos,
                  alerta: m.estadoFondos == 'REEMBOLSADO',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Detalle de un retiro de fondos con sus intentos (#obtenerRetiroFondos).
class PaginaRetiroFondos extends StatefulWidget {
  const PaginaRetiroFondos({
    super.key,
    required this.cliente,
    required this.id,
  });
  final Cliente cliente;
  final String id;
  @override
  State<PaginaRetiroFondos> createState() => _PaginaRetiroFondosState();
}

class _PaginaRetiroFondosState extends State<PaginaRetiroFondos> {
  RetiroFondos? retiro;
  ErrorApi? error;
  bool cargando = true;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      final datos = await widget.cliente.obtenerRetiroFondos(widget.id);
      if (mounted) setState(() => retiro = datos);
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e != null && const {400, 403, 404}.contains(e.estado)) {
      return MensajePagina(
        titulo: 'No encontramos este retiro',
        detalle: 'Revisa la lista de tus retiros de fondos.',
        icono: Lucide.searchX,
        children: [
          Boton('Ver mis retiros', alPulsar: () => context.go(rutaSaldo)),
        ],
      );
    }
    final r = retiro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Volver('Saldo y retiro de fondos', rutaSaldo),
        Titulo('Retiro de fondos', tamano: tamanoTitulo(context)),
        const SizedBox(height: 24),
        EstadoCarga(
          cargando: cargando,
          error: e,
          reintentar: cargar,
          child: r == null
              ? const SizedBox.shrink()
              : TarjetaSeccion(
                  titulo: pesos(r.monto),
                  children: [
                    Insignia(
                      estadosRetiroFondos[r.estado] ?? r.estado,
                      alerta: r.estado == 'FALLIDO_REVERTIDO',
                    ),
                    const SizedBox(height: 20),
                    Dato('Cuenta de destino', [
                      r.cuentaDestino.titular,
                      '${r.cuentaDestino.banco} · ${r.cuentaDestino.resumen}',
                    ]),
                    Dato('Pedido el', [fechaHora(r.solicitadoEn)]),
                    if (r.transferidoEn case final t?)
                      Dato('Transferido el', [fechaHora(t)]),
                    if (r.estado == 'FALLIDO_REVERTIDO')
                      const Dato('Qué pasó', [
                        'La transferencia no se pudo completar y el monto '
                            'volvió a tu saldo disponible.',
                      ]),
                    Dato('Intentos de transferencia', [
                      if (r.intentos.isEmpty) 'Aún no hay intentos.',
                      for (final i in r.intentos)
                        'Intento ${i.intento} · ${fechaHora(i.ejecutadoEn)} · '
                            '${resultadosIntento[i.resultado] ?? i.resultado}',
                    ]),
                  ],
                ),
        ),
      ],
    );
  }
}

const resultadosIntento = {
  'ACEPTADA': 'Aceptado',
  'RECHAZADA': 'Rechazado',
  'SIN_RESPUESTA': 'Sin respuesta',
};
