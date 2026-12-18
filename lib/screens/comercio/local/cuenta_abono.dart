import 'package:material_ui/material_ui.dart';

import '../../../app/tema.dart';
import '../../../models/finanzas.dart';
import '../../../services/cliente.dart';
import '../../../services/finanzas.dart';
import '../../../widgets/formulario.dart';
import '../../../widgets/iconos.dart';
import '../../../widgets/piezas.dart';
import '../piezas_dinero.dart';
import 'reglas_cuenta.dart';

/// Cuenta de abono del local (RF-06): enmascarada, o el formulario para
/// registrarla o reemplazarla.
class SeccionCuentaAbono extends StatefulWidget {
  const SeccionCuentaAbono({
    super.key,
    required this.cliente,
    required this.avisos,
    required this.inicial,
  });
  final Cliente cliente;
  final Avisos avisos;
  final CuentaAbono? inicial;
  @override
  State<SeccionCuentaAbono> createState() => _SeccionCuentaAbonoState();
}

class _SeccionCuentaAbonoState extends State<SeccionCuentaAbono> {
  static const ruta = '/comercio/local';
  final titular = TextEditingController(),
      rut = TextEditingController(),
      banco = TextEditingController(),
      numero = TextEditingController();
  final focos = {for (final c in camposCuenta) c: FocusNode()};
  String? tipo;
  late CuentaAbono? cuenta = widget.inicial;
  late bool editando = cuenta == null;
  bool intento = false, guardando = false;
  String? errorGuardar;
  Map<String, String> erroresServidor = {};

  @override
  void initState() {
    super.initState();
    for (final c in [titular, rut, banco, numero]) {
      c.addListener(_cambio);
    }
  }

  void _cambio() => setState(() {});

  ({Map<String, String> errores, DatosCuentaAbono? datos}) get _validacion =>
      validarCuenta(
        titular: titular.text,
        rut: rut.text,
        banco: banco.text,
        tipo: tipo,
        numero: numero.text,
      );

  void _limpiar() {
    for (final c in [titular, rut, banco, numero]) {
      c.clear();
    }
    tipo = null;
    intento = false;
    errorGuardar = null;
    erroresServidor = {};
  }

  Future<void> guardar() async {
    if (guardando) return;
    final v = _validacion;
    setState(() {
      intento = true;
      errorGuardar = null;
      erroresServidor = {};
    });
    if (v.datos == null) {
      final primero = camposCuenta.firstWhere(v.errores.containsKey);
      return enfocarError(focos[primero]!);
    }
    setState(() => guardando = true);
    try {
      final guardada = await widget.cliente.registrarCuentaAbono(v.datos!);
      if (!mounted) return;
      setState(() {
        cuenta = guardada;
        editando = false;
        _limpiar();
      });
      widget.avisos.mostrar(ruta, 'Cuenta de abono guardada.');
    } catch (fallo) {
      if (!mounted) return;
      final e = comoErrorApi(fallo);
      setState(() {
        if (e.codigo == 'RUT_INVALIDO') {
          erroresServidor = {'rut': e.mensaje};
        } else {
          errorGuardar = e.mensaje;
        }
      });
      if (erroresServidor.isNotEmpty) enfocarError(focos['rut']!);
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  void dispose() {
    for (final c in [titular, rut, banco, numero]) {
      c.dispose();
    }
    for (final f in focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => editando ? _formulario() : _cuenta();

  Widget _cuenta() {
    final c = cuenta!;
    return TarjetaSeccion(
      titulo: 'Cuenta de abono',
      children: [
        Dato('Titular', [c.titular]),
        Dato('Banco', [c.banco]),
        Dato('Cuenta', [c.resumen]),
        Text(
          'Solo se muestran los últimos 4 dígitos.',
          style: letra(tamano: 15, color: textoSuave, alto: 1.5),
        ),
        const SizedBox(height: 20),
        Boton(
          'Cambiar cuenta',
          icono: Lucide.pencil,
          variante: Variante.claro,
          alPulsar: () => setState(() {
            _limpiar();
            editando = true;
            enfocarError(focos['titular']!);
          }),
        ),
      ],
    );
  }

  Widget _formulario() {
    final errores = intento
        ? {..._validacion.errores, ...erroresServidor}
        : erroresServidor;
    Widget texto(
      String campo,
      String nombre,
      TextEditingController c, {
      String? ayuda,
      bool corto = false,
      TextInputType? teclado,
      bool soloNumeros = false,
    }) => Campo(
      nombre: nombre,
      ayuda: ayuda,
      error: errores[campo],
      child: CampoTexto(
        controlador: c,
        foco: focos[campo],
        corto: corto,
        teclado: teclado,
        soloNumeros: soloNumeros,
        invalido: errores.containsKey(campo),
        alEnviar: guardar,
      ),
    );
    return TarjetaSeccion(
      titulo: cuenta == null ? 'Registrar cuenta de abono' : 'Cambiar cuenta',
      children: [
        Text(
          'Si ya tienes una registrada, esta la reemplaza. No puedes '
          'cambiarla con pedidos pendientes de retiro ni con un retiro de '
          'fondos en curso. Todos los campos son obligatorios.',
          style: letra(color: textoSuave, alto: 1.6),
        ),
        const SizedBox(height: 28),
        texto('titular', 'Titular', titular),
        const SizedBox(height: 28),
        texto(
          'rut',
          'RUT del titular',
          rut,
          ayuda: 'Con guion y dígito verificador. Ejemplo: 76543210-3',
          corto: true,
        ),
        const SizedBox(height: 28),
        Campo(
          nombre: 'Banco',
          ayuda: 'Escribe para buscar o elige de la lista.',
          error: errores['banco'],
          child: CampoSugerencias(
            controlador: banco,
            foco: focos['banco']!,
            filtrar: filtrarBancos,
            pista: 'Ej.: Banco de Chile',
            invalido: errores.containsKey('banco'),
          ),
        ),
        const SizedBox(height: 28),
        Campo(
          nombre: 'Tipo de cuenta',
          error: errores['tipo'],
          child: CampoLista<String>(
            valor: tipo,
            pista: 'Elige uno',
            opciones: tiposCuenta,
            foco: focos['tipo'],
            invalido: errores.containsKey('tipo'),
            alCambiar: (v) => setState(() => tipo = v),
          ),
        ),
        const SizedBox(height: 28),
        texto(
          'numero',
          'Número de cuenta',
          numero,
          ayuda: 'Solo números, entre 6 y 20 dígitos.',
          corto: true,
          soloNumeros: true,
        ),
        const SizedBox(height: 28),
        if (errorGuardar != null) ...[
          MensajeError(errorGuardar),
          const SizedBox(height: 16),
        ],
        Acciones(
          children: [
            Boton(
              guardando ? 'Guardando…' : 'Guardar cuenta',
              alPulsar: guardando ? null : guardar,
            ),
            if (cuenta != null)
              Boton(
                'Cancelar',
                variante: Variante.claro,
                alPulsar: guardando
                    ? null
                    : () => setState(() {
                        _limpiar();
                        editando = false;
                      }),
              ),
          ],
        ),
      ],
    );
  }
}
