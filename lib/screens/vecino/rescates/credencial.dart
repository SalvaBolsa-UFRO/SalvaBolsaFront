import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/compra.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/compra.dart';
import '../../../services/formato.dart';
import '../../../services/plataforma.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../../../widgets/qr_marca.dart';
import '../compra/reglas_compra.dart';
import 'reglas_rescates.dart';

/// Espera mínima para volver a pedir una credencial que llegó vencida.
const reintento = Duration(seconds: 30);

const avisoGuardada = 'Sin conexión: mostramos la credencial guardada.';

/// Fallas de red, no respuestas del servidor: solo con ellas se usa la
/// credencial guardada (RNF-16).
bool sinRed(ErrorApi e) =>
    e.codigo == 'SIN_CONEXION' || e.codigo == errorSinRespuesta.codigo;

Credencial? _vigente(String? json) {
  if (json == null) return null;
  try {
    final c = Credencial.fromJson(jsonDecode(json) as Map<String, dynamic>);
    return c.expiraEn.isAfter(clock.now()) ? c : null;
  } catch (_) {
    return null;
  }
}

/// Credenciales guardadas que aún no vencen: pedido → credencial.
Future<Map<String, Credencial>> credencialesVigentes() async {
  try {
    return {
      for (final MapEntry(:key, :value)
          in (await Plataforma.credenciales.todas()).entries)
        key: ?_vigente(value),
    };
  } catch (_) {
    return {};
  }
}

/// Credencial de retiro (RF-22, IU-07). Se pide de nuevo al vencer: el
/// backend entrega otra. Cada credencial cargada se guarda para verla sin
/// conexión mientras no venza (RNF-16): cifrada en el teléfono y, en la web,
/// solo en memoria mientras la pestaña siga abierta.
class PaginaCredencial extends StatefulWidget {
  const PaginaCredencial({
    super.key,
    required this.cliente,
    required this.pedidoId,
  });
  final Cliente cliente;
  final String pedidoId;
  @override
  State<PaginaCredencial> createState() => _PaginaCredencialState();
}

class _PaginaCredencialState extends State<PaginaCredencial> {
  Credencial? credencial;
  ErrorApi? error;
  bool cargando = true, guardada = false;
  Timer? renovar;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  @override
  void dispose() {
    renovar?.cancel();
    super.dispose();
  }

  Future<void> cargar() async {
    renovar?.cancel();
    setState(() {
      cargando = credencial == null;
      error = null;
    });
    try {
      final c = await widget.cliente.obtenerCredencial(widget.pedidoId);
      if (!mounted) return;
      setState(() {
        credencial = c;
        guardada = false;
      });
      unawaited(
        Plataforma.credenciales.guardar(
          widget.pedidoId,
          jsonEncode(c.toJson()),
        ),
      );
      final falta = c.expiraEn.difference(clock.now());
      renovar = Timer(
        // Si el reloj de este equipo va adelantado, no se pide a cada rato.
        falta > Duration.zero ? falta + const Duration(seconds: 1) : reintento,
        cargar,
      );
    } catch (fallo) {
      final e = comoErrorApi(fallo);
      final copia = credencial == null && sinRed(e)
          ? await guardadaVigente()
          : null;
      if (!mounted) return;
      setState(() {
        error = e;
        if (copia != null) {
          credencial = copia;
          guardada = true;
          // Al vencer se vuelve a pedir; sin conexión deja de mostrarse.
          renovar = Timer(
            copia.expiraEn.difference(clock.now()) + const Duration(seconds: 1),
            cargar,
          );
        }
        // Un pedido resuelto o ajeno deja de mostrar la credencial (A3).
        if (error!.estado != 0 && error!.estado < 500) credencial = null;
      });
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  /// La credencial guardada de este pedido, si aún no vence.
  Future<Credencial?> guardadaVigente() async {
    try {
      return _vigente(await Plataforma.credenciales.leer(widget.pedidoId));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = error;
    // Sin conexión, una credencial vencida ya no se muestra (RNF-16).
    final c = e != null && (credencial?.expiraEn.isBefore(clock.now()) ?? false)
        ? null
        : credencial;
    if (e != null && c == null && e.estado != 0 && e.estado < 500) {
      final (titulo, detalle) = switch (e.codigo) {
        'PEDIDO_RESUELTO' => (
          'Este pedido ya fue resuelto',
          'La credencial ya no sirve para retirar.',
        ),
        'TRANSICION_NO_PERMITIDA' => (
          'Este pedido aún no tiene el pago confirmado',
          'La credencial aparece cuando el pago está aprobado.',
        ),
        _ => (
          'No encontramos esta credencial',
          'Revisa tus pedidos en Mis rescates.',
        ),
      };
      return MensajePagina(
        titulo: titulo,
        detalle: detalle,
        icono: Lucide.ticket,
        children: [
          Boton('Ir a Mis rescates', alPulsar: () => context.go(rutaRescates)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Volver('Volver a Mis rescates', rutaRescates),
        Titulo('Credencial de retiro', tamano: tamanoTitulo(context)),
        const Bajada(
          'Muéstrala en el local para retirar tu pedido. No es un medio de '
          'pago.',
        ),
        const SizedBox(height: 28),
        EstadoCarga(
          cargando: cargando,
          error: c == null ? e : null,
          reintentar: cargar,
          child: c == null
              ? const SizedBox.shrink()
              : _Contenido(c, error: e, guardada: guardada, reintentar: cargar),
        ),
      ],
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido(
    this.c, {
    required this.error,
    required this.guardada,
    required this.reintentar,
  });
  final Credencial c;
  final ErrorApi? error;

  /// Se muestra la copia guardada porque no hay conexión.
  final bool guardada;
  final VoidCallback reintentar;
  @override
  Widget build(BuildContext context) {
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    final suave = letra(tamano: 15, color: textoSuave, alto: 1.6);
    Widget dato(String nombre, String valor) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nombre, style: suave),
          Text(valor, style: letra(peso: 600, alto: 1.5)),
        ],
      ),
    );
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Titulo(c.nombreComercial, tamano: 24, nivel: 2),
        Text('Pedido ${c.numeroPedido}', style: suave),
        const SizedBox(height: 16),
        dato('Dirección', '${c.direccion}, ${comunas[c.comuna] ?? c.comuna}'),
        const SizedBox(height: 12),
        dato('Horario de retiro', ventanaRetiro(c.inicio, c.fin)),
        const SizedBox(height: 12),
        dato('Límite de retiro', hora(c.limiteRetiro)),
        const SizedBox(height: 12),
        dato('Credencial válida hasta', fechaHora(c.expiraEn)),
        const SizedBox(height: 12),
        dato('Bolsas', c.items.map((i) => i.nombre).join(', ')),
        if (c.venceAntesDelLimiteRetiro) ...[
          const SizedBox(height: 16),
          _Nota(
            'Esta credencial vence antes del límite de retiro. Con esta '
            'página abierta y conexión, se renueva sola a las '
            '${hora(c.expiraEn)}.',
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 16),
          if (guardada) Text(avisoGuardada, style: letra(peso: 600, alto: 1.6)),
          MensajeError('No se pudo renovar la credencial. ${error!.mensaje}'),
          Boton('Reintentar', variante: Variante.claro, alPulsar: reintentar),
        ],
      ],
    );
    final codigo = _Codigo(c);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(angosto ? 20 : 32),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: LayoutBuilder(
        builder: (_, medidas) {
          final boton = Boton(
            'Ver a pantalla completa',
            icono: Lucide.maximize,
            variante: Variante.claro,
            alPulsar: () => pantallaCompleta(context, c),
          );
          if (medidas.maxWidth < 700) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                codigo,
                const SizedBox(height: 16),
                boton,
                const SizedBox(height: 24),
                datos,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [codigo, const SizedBox(height: 16), boton],
                ),
              ),
              const SizedBox(width: 40),
              Expanded(child: datos),
            ],
          );
        },
      ),
    );
  }
}

/// QR y código de respaldo de 6 dígitos.
class _Codigo extends StatelessWidget {
  const _Codigo(this.c, {this.grande = false});
  final Credencial c;
  final bool grande;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: grande ? 420 : 300),
          child: AspectRatio(
            aspectRatio: 1,
            child: Semantics(
              image: true,
              label: 'Código QR de retiro del pedido ${c.numeroPedido}',
              child: QrMarca(c.qrToken),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      MergeSemantics(
        child: Column(
          children: [
            Text(
              'Código de respaldo',
              style: letra(tamano: 15, color: textoSuave, alto: 1.5),
            ),
            Text(
              c.codigoRespaldo,
              semanticsLabel: deletrear(c.codigoRespaldo),
              style:
                  letra(
                    tamano: grande ? 44 : 36,
                    peso: 700,
                    color: verdeOscuro,
                    alto: 1.3,
                  ).copyWith(
                    letterSpacing: 6,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _CopiarCodigo(c.codigoRespaldo),
    ],
  );
}

/// Copia el código de respaldo de un toque y lo confirma por 2 segundos.
class _CopiarCodigo extends StatefulWidget {
  const _CopiarCodigo(this.codigo);
  final String codigo;
  @override
  State<_CopiarCodigo> createState() => _CopiarCodigoState();
}

class _CopiarCodigoState extends State<_CopiarCodigo> {
  Timer? volver;
  bool copiado = false;

  Future<void> copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.codigo));
    if (!mounted) return;
    volver?.cancel();
    setState(() => copiado = true);
    volver = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => copiado = false);
    });
  }

  @override
  void didUpdateWidget(_CopiarCodigo anterior) {
    super.didUpdateWidget(anterior);
    // Al renovarse la credencial cambia el código: el aviso ya no aplica.
    if (anterior.codigo != widget.codigo) {
      volver?.cancel();
      copiado = false;
    }
  }

  @override
  void dispose() {
    volver?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Boton(
      copiado ? 'Código copiado' : 'Copiar código',
      icono: copiado ? Lucide.copyCheck : Lucide.copy,
      variante: Variante.claro,
      etiqueta: copiado
          ? 'Código de respaldo copiado'
          : 'Copiar el código de respaldo',
      alPulsar: copiar,
    ),
  );
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xfffff3df),
      border: Border.all(color: naranja),
      borderRadius: BorderRadius.circular(radio),
    ),
    child: Text(texto, style: letra(alto: 1.6)),
  );
}

/// IU-07: QR a pantalla completa con el código, el comercio, el límite de
/// retiro y el vencimiento de la credencial.
void pantallaCompleta(BuildContext context, Credencial c) => showDialog<void>(
  context: context,
  builder: (contexto) => Dialog.fullscreen(
    backgroundColor: Colors.white,
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Boton(
                'Cerrar',
                icono: Lucide.x,
                variante: Variante.claro,
                alPulsar: () => Navigator.of(contexto).pop(),
              ),
            ),
            const SizedBox(height: 8),
            Titulo(
              c.nombreComercial,
              tamano: 28,
              nivel: 2,
              alineacion: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _Codigo(c, grande: true),
            const SizedBox(height: 16),
            Text(
              'Retiro hasta las ${hora(c.limiteRetiro)}',
              textAlign: TextAlign.center,
              style: letra(peso: 650, alto: 1.6),
            ),
            Text(
              'Credencial válida hasta ${fechaHora(c.expiraEn)}',
              textAlign: TextAlign.center,
              style: letra(color: textoSuave, alto: 1.6),
            ),
          ],
        ),
      ),
    ),
  ),
);
