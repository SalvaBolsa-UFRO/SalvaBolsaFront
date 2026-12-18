import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/vecino.dart';
import '../../../services/cliente.dart';
import '../../../services/formato.dart';
import '../../../services/perfil_vecino.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';

const rutaPerfil = '/vecino/perfil';

/// Pide el perfil compartido y entrega la página cuando está listo.
class CargaPerfil extends StatefulWidget {
  const CargaPerfil({super.key, required this.perfil, required this.pagina});
  final PerfilVecino perfil;
  final Widget Function(Perfil) pagina;
  @override
  State<CargaPerfil> createState() => _CargaPerfilState();
}

class _CargaPerfilState extends State<CargaPerfil> {
  @override
  void initState() {
    super.initState();
    // El menú también lo pide: así no se repite la llamada.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.perfil.cargar());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.perfil,
    builder: (_, _) {
      final p = widget.perfil.perfil;
      return EstadoCarga(
        cargando: p == null && widget.perfil.error == null,
        error: p == null ? widget.perfil.error : null,
        reintentar: () => widget.perfil.cargar(forzar: true),
        child: p == null ? const SizedBox.shrink() : widget.pagina(p),
      );
    },
  );
}

/// Perfil del vecino (RF-05 y RF-24): datos, preferencias y ahorro.
class PaginaPerfil extends StatelessWidget {
  const PaginaPerfil({super.key, required this.perfil});
  final PerfilVecino perfil;
  @override
  Widget build(BuildContext context) => CargaPerfil(
    perfil: perfil,
    pagina: (p) {
      final angosto = MediaQuery.sizeOf(context).width <= 900;
      final tarjetas = Column(
        children: [
          _Tarjeta(
            titulo: 'Datos personales',
            editar: 'Editar datos personales',
            destino: '$rutaPerfil/datos',
            datos: [
              ('Nombre', [p.nombre]),
              (
                'Correo',
                [
                  p.email,
                  if (p.emailPendienteVerificacion != null)
                    'Falta confirmar ${p.emailPendienteVerificacion}.',
                ],
              ),
              ('Celular', [telefono(p.telefono)]),
              ('Zona de búsqueda', [zona(barrio: p.barrio, comuna: p.comuna)]),
            ],
          ),
          const SizedBox(height: 24),
          _Tarjeta(
            titulo: 'Preferencias',
            editar: 'Editar preferencias',
            destino: '$rutaPerfil/preferencias',
            datos: [
              (
                'Recordatorio de retiro',
                ['${p.preferencias.anticipacionRecordatorioMin} minutos antes'],
              ),
              (
                'Cómo te avisamos',
                [for (final c in p.preferencias.canales) canales[c] ?? c],
              ),
            ],
          ),
        ],
      );
      final metricas = _Metricas(perfil: perfil);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 88,
                  height: 88,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: verde,
                    borderRadius: BorderRadius.circular(radioGrande),
                  ),
                  child: Text(
                    iniciales(p.nombre),
                    style: letra(
                      titulo: true,
                      tamano: 30,
                      peso: 550,
                      alto: 1,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Titulo(p.nombre, tamano: tamanoTitulo(context)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Lucide.mapPin, size: 18, color: textoSuave),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            zona(barrio: p.barrio, comuna: p.comuna),
                            style: letra(color: textoSuave, alto: 1.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 40),
          if (angosto) ...[
            tarjetas,
            const SizedBox(height: 40),
            metricas,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: tarjetas),
                const SizedBox(width: 40),
                Expanded(flex: 7, child: metricas),
              ],
            ),
        ],
      );
    },
  );
}

/// Tarjeta con una lista de datos y un botón para editarlos.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.editar,
    required this.destino,
    required this.datos,
  });
  final String titulo, editar, destino;
  final List<(String, List<String>)> datos;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borde),
      borderRadius: BorderRadius.circular(radioGrande),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.only(bottom: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: borde)),
          ),
          child: Titulo(titulo, tamano: 22, nivel: 2),
        ),
        const SizedBox(height: 20),
        for (final (nombre, valores) in datos) ...[
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: letra(tamano: 15, color: textoSuave)),
                for (final v in valores)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      v,
                      style: letra(
                        alto: 1.6,
                        color: v.startsWith('Falta confirmar') ? cafe : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        const SizedBox(height: 6),
        Boton(
          editar,
          icono: Lucide.pencil,
          variante: Variante.claro,
          alPulsar: () => context.go(destino),
        ),
      ],
    ),
  );
}

/// Ahorro y bolsas rescatadas (#42).
class _Metricas extends StatefulWidget {
  const _Metricas({required this.perfil});
  final PerfilVecino perfil;
  @override
  State<_Metricas> createState() => _MetricasState();
}

class _MetricasState extends State<_Metricas> {
  Metricas? metricas;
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
      final datos = await widget.perfil.metricas();
      if (mounted) setState(() => metricas = datos);
    } catch (fallo) {
      if (mounted) setState(() => error = comoErrorApi(fallo));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = metricas;
    Widget cifra(IconData icono, String nombre, String valor, bool oscura) {
      final color = oscura ? Colors.white : verdeOscuro;
      return MergeSemantics(
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: oscura ? verde : Colors.white,
            border: Border.all(color: oscura ? verde : borde),
            borderRadius: BorderRadius.circular(radioGrande),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, size: 22, color: oscura ? Colors.white : texto),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      nombre,
                      style: letra(
                        color: oscura ? Colors.white : texto,
                        alto: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                valor,
                style: letra(
                  titulo: true,
                  tamano: (MediaQuery.sizeOf(context).width * .04).clamp(
                    32.0,
                    40.0,
                  ),
                  peso: 650,
                  alto: 1.2,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Titulo('Tus rescates en cifras', tamano: 24, nivel: 2),
        const SizedBox(height: 20),
        EstadoCarga(
          cargando: cargando,
          error: error,
          reintentar: cargar,
          child: m == null
              ? const SizedBox.shrink()
              : LayoutBuilder(
                  builder: (_, medidas) {
                    final partes = [
                      cifra(
                        Lucide.piggyBank,
                        'Ahorro acumulado',
                        pesos(m.ahorroAcumulado),
                        false,
                      ),
                      cifra(
                        Lucide.shoppingBag,
                        'Bolsas rescatadas',
                        '${m.bolsasRescatadas}',
                        true,
                      ),
                    ];
                    if (medidas.maxWidth < 460) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          partes[0],
                          const SizedBox(height: 20),
                          partes[1],
                        ],
                      );
                    }
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: partes[0]),
                          const SizedBox(width: 20),
                          Expanded(child: partes[1]),
                        ],
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 16),
        Text(
          'Se cuentan solo las bolsas que retiraste.',
          style: letra(color: textoSuave, alto: 1.6),
        ),
      ],
    );
  }
}
