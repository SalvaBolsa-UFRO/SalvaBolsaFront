import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/tema.dart';
import '../services/plataforma.dart';
import '../services/cliente.dart';
import 'iconos.dart';
import 'piezas.dart';

/// Lleva el foco al campo con error. Si el campo ya lo tenía (se acababa de
/// escribir en él), en la web el clic en el botón deja el foco del navegador
/// fuera del campo: se suelta y se vuelve a pedir en el cuadro siguiente.
void enfocarError(FocusNode foco) {
  if (foco.hasFocus) foco.unfocus();
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (foco.context?.mounted ?? false) foco.requestFocus();
    })
    ..scheduleFrame();
}

/// Tamaño del título principal de una página, como en la web anterior.
double tamanoTitulo(BuildContext context) =>
    (MediaQuery.sizeOf(context).width * .04).clamp(32.0, 40.0);

/// Bajada gris bajo un título.
class Bajada extends StatelessWidget {
  const Bajada(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(texto, style: letra(color: textoSuave, alto: 1.6)),
  );
}

/// Enlace con flecha para volver a la página anterior de la sección.
class Volver extends StatelessWidget {
  const Volver(this.texto, this.destino, {super.key});
  final String texto, destino;
  @override
  // En el teléfono la flecha de la barra superior cumple esta función.
  Widget build(BuildContext context) => Plataforma.movil
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextButton(
            style: estiloBoton(
              alto: 44,
              peso: 400,
              relleno: const EdgeInsets.symmetric(horizontal: 4),
              radioBorde: 4,
              decoracion: TextDecoration.underline,
            ),
            onPressed: () => context.go(destino),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Lucide.arrowLeft, size: 18),
                const SizedBox(width: 8),
                Flexible(child: Text(texto)),
              ],
            ),
          ),
        );
}

/// Muestra "Cargando…" o el error con Reintentar; si no, el contenido.
class EstadoCarga extends StatelessWidget {
  const EstadoCarga({
    super.key,
    required this.cargando,
    required this.error,
    required this.reintentar,
    required this.child,
  });
  final bool cargando;
  final ErrorApi? error;
  final VoidCallback reintentar;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (cargando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Semantics(
          liveRegion: true,
          child: Text('Cargando…', style: letra(color: textoSuave)),
        ),
      );
    }
    final fallo = error;
    if (fallo == null) return child;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: rojo),
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(fallo.mensaje, style: letra(alto: 1.6)),
          ),
          const SizedBox(height: 16),
          Boton('Reintentar', variante: Variante.claro, alPulsar: reintentar),
        ],
      ),
    );
  }
}

/// Mensaje breve tras guardar ("Producto guardado."). Se muestra en la
/// página de destino y se borra al ir a otra.
class Avisos extends ChangeNotifier {
  String? texto, ruta;
  void mostrar(String ruta, String texto) {
    this.ruta = ruta;
    this.texto = texto;
    notifyListeners();
  }

  void borrar() {
    if (texto == null) return;
    texto = ruta = null;
    notifyListeners();
  }
}

class AvisoPagina extends StatelessWidget {
  const AvisoPagina({super.key, required this.avisos, required this.ruta});
  final Avisos avisos;
  final String ruta;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: avisos,
    builder: (_, _) {
      final texto = avisos.ruta == ruta ? avisos.texto : null;
      return Semantics(
        liveRegion: true,
        child: texto == null
            ? const SizedBox(width: double.infinity)
            : Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 24),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: verdeSuave,
                  borderRadius: BorderRadius.circular(radio),
                ),
                child: Text(texto, style: letra(color: verdeOscuro, peso: 600)),
              ),
      );
    },
  );
}

/// Tarjeta blanca que contiene un formulario.
class Formulario extends StatelessWidget {
  const Formulario({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final angosto = MediaQuery.sizeOf(context).width <= 600;
    return Container(
      constraints: const BoxConstraints(maxWidth: 780),
      margin: const EdgeInsets.only(top: 32),
      padding: EdgeInsets.all(angosto ? 20 : 32),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(radioGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, hijo) in children.indexed) ...[
            if (i > 0) const SizedBox(height: 28),
            hijo,
          ],
        ],
      ),
    );
  }
}

/// Texto de error en rojo.
class MensajeError extends StatelessWidget {
  const MensajeError(this.texto, {super.key});
  final String? texto;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: texto == null || texto!.isEmpty
        ? const SizedBox(width: double.infinity)
        : Text(texto!, style: letra(color: rojo, peso: 550, alto: 1.6)),
  );
}

/// Campo con su nombre, ayuda y error. El lector de pantalla lee todo
/// junto al llegar al campo.
class Campo extends StatelessWidget {
  const Campo({
    super.key,
    required this.nombre,
    this.ayuda,
    this.error,
    required this.child,
  });
  final String nombre;
  final String? ayuda, error;
  final Widget child;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(nombre, style: letra(peso: 650, alto: 1.6)),
        if (ayuda != null) ...[
          const SizedBox(height: 6),
          Text(ayuda!, style: letra(tamano: 15, color: textoSuave, alto: 1.5)),
        ],
        const SizedBox(height: 6),
        child,
        if (error != null) ...[const SizedBox(height: 6), MensajeError(error)],
      ],
    ),
  );
}

/// Caja de texto con el aspecto de la web anterior.
/// Campo de texto que filtra una lista mientras se escribe y la muestra
/// entera al enfocarlo, para elegir con el ratón o el teclado.
class CampoSugerencias extends StatelessWidget {
  const CampoSugerencias({
    super.key,
    required this.controlador,
    required this.foco,
    required this.filtrar,
    this.invalido = false,
    this.pista,
    this.alEnviar,
  });
  final TextEditingController controlador;
  final FocusNode foco;
  final List<String> Function(String escrito) filtrar;
  final bool invalido;
  final String? pista;
  final VoidCallback? alEnviar;

  @override
  Widget build(BuildContext context) => RawAutocomplete<String>(
    textEditingController: controlador,
    focusNode: foco,
    optionsBuilder: (valor) => filtrar(valor.text),
    fieldViewBuilder: (context, c, f, enviar) => CampoTexto(
      controlador: c,
      foco: f,
      invalido: invalido,
      pista: pista,
      sufijo: const Icon(Lucide.chevronDown, size: 20, color: verdeOscuro),
      alEnviar: () {
        enviar();
        alEnviar?.call();
      },
    ),
    optionsViewBuilder: (context, elegir, opciones) => Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        color: Colors.white,
        borderRadius: BorderRadius.circular(radio),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300, maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            shrinkWrap: true,
            children: [
              for (final (i, o) in opciones.indexed)
                Builder(
                  builder: (context) {
                    final marcada =
                        AutocompleteHighlightedOption.of(context) == i;
                    return InkWell(
                      onTap: () => elegir(o),
                      child: Container(
                        color: marcada ? arena : null,
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(o, style: letra(color: texto)),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CampoTexto extends StatelessWidget {
  const CampoTexto({
    super.key,
    required this.controlador,
    this.foco,
    this.invalido = false,
    this.corto = false,
    this.lineas = 1,
    this.soloLectura = false,
    this.teclado,
    this.autocompletar,
    this.pista,
    this.alCambiar,
    this.alEnviar,
    this.oculto = false,
    this.sufijo,
    this.soloNumeros = false,
    this.pesos = false,
    this.celular = false,
  });
  final TextEditingController controlador;

  /// Celular chileno: "+56" fijo delante y solo 9 dígitos.
  final bool celular;

  /// Solo deja escribir dígitos (cantidades, códigos, cuentas).
  final bool soloNumeros;

  /// Monto en pesos: solo dígitos, con "$" delante y el punto de miles al
  /// escribir ("6700" se ve "6.700").
  final bool pesos;

  /// Oculta lo escrito (contraseñas).
  final bool oculto;

  /// Botón dentro del campo, a la derecha (por ejemplo, mostrar la clave).
  final Widget? sufijo;

  /// Texto gris que se ve mientras el campo está vacío.
  final String? pista;
  final FocusNode? foco;
  final bool invalido, corto, soloLectura;
  final int lineas;
  final TextInputType? teclado;
  final Iterable<String>? autocompletar;
  final ValueChanged<String>? alCambiar;
  final VoidCallback? alEnviar;
  @override
  Widget build(BuildContext context) {
    OutlineInputBorder linea(Color color, double ancho) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radio),
      borderSide: BorderSide(color: color, width: ancho),
    );
    final normal = invalido ? linea(rojo, 2) : linea(textoSuave, 1);
    final campo = TextField(
      controller: controlador,
      focusNode: foco,
      readOnly: soloLectura,
      obscureText: oculto,
      enableSuggestions: !oculto,
      autocorrect: !oculto,
      minLines: lineas,
      maxLines: lineas,
      keyboardType: lineas > 1
          ? TextInputType.multiline
          : celular
          ? TextInputType.phone
          : (soloNumeros || pesos ? TextInputType.number : teclado),
      inputFormatters: [
        if (celular) const FormatoCelular(),
        if (soloNumeros || pesos) FilteringTextInputFormatter.digitsOnly,
        if (pesos) const FormatoMiles(),
      ],
      autofillHints: autocompletar,
      onChanged: alCambiar,
      onSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
      style: letra(color: texto, alto: 1.5),
      cursorColor: verdeOscuro,
      decoration: InputDecoration(
        isDense: true,
        hintText: pista,
        hintStyle: letra(color: textoSuave, alto: 1.5),
        prefixText: pesos
            ? '\$ '
            : celular
            ? '+56 '
            : null,
        prefixStyle: letra(color: texto, alto: 1.5),
        filled: true,
        fillColor: soloLectura ? arena : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: normal,
        enabledBorder: normal,
        focusedBorder: linea(cafe, 3),
        suffixIcon: sufijo,
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: 48,
          maxWidth: corto ? 260 : double.infinity,
        ),
        child: campo,
      ),
    );
  }
}

/// Deja solo los 9 dígitos de un celular chileno. Al pegar
/// "+56 9 1234 5678" quita el 56 del país.
class FormatoCelular extends TextInputFormatter {
  const FormatoCelular();
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue nuevo,
  ) {
    var d = nuevo.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 9 && d.startsWith('56')) d = d.substring(2);
    if (d.length > 9) d = d.substring(0, 9);
    return TextEditingValue(
      text: d,
      selection: TextSelection.collapsed(offset: d.length),
    );
  }
}

/// Aviso en vivo de un celular de 9 dígitos, o null si está vacío o bien.
String? avisoCelular(String digitos) {
  if (digitos.isEmpty) return null;
  if (!digitos.startsWith('9')) return 'Los celulares en Chile empiezan con 9.';
  final faltan = 9 - digitos.length;
  if (faltan > 0) {
    return faltan == 1 ? 'Falta 1 dígito.' : 'Faltan $faltan dígitos.';
  }
  return null;
}

/// Celular chileno con "+56" fijo. Mientras se escribe dice cuántos dígitos
/// faltan o si no empieza con 9; el error del envío tiene prioridad.
class CampoCelular extends StatefulWidget {
  const CampoCelular({
    super.key,
    required this.nombre,
    required this.controlador,
    this.foco,
    this.error,
    this.alEnviar,
  });
  final String nombre;
  final TextEditingController controlador;
  final FocusNode? foco;
  final String? error;
  final VoidCallback? alEnviar;
  @override
  State<CampoCelular> createState() => _CampoCelularState();
}

class _CampoCelularState extends State<CampoCelular> {
  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_cambio);
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_cambio);
    super.dispose();
  }

  void _cambio() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final digitos = widget.controlador.text;
    final aviso = avisoCelular(digitos);
    final listo = digitos.length == 9 && aviso == null;
    return Campo(
      nombre: widget.nombre,
      ayuda: '9 dígitos, empieza con 9. Ejemplo: 9 1234 5678.',
      error: widget.error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoTexto(
            controlador: widget.controlador,
            foco: widget.foco,
            corto: true,
            celular: true,
            invalido: widget.error != null,
            autocompletar: const [AutofillHints.telephoneNumberNational],
            alEnviar: widget.alEnviar,
          ),
          if (widget.error == null && (aviso != null || listo)) ...[
            const SizedBox(height: 6),
            Regla(
              texto: aviso ?? 'Celular completo.',
              cumple: listo,
              marcar: !listo,
            ),
          ],
        ],
      ),
    );
  }
}

/// Una regla con su icono: verde si se cumple; roja si se marca como
/// incumplida; gris mientras no hay nada escrito.
class Regla extends StatelessWidget {
  const Regla({
    super.key,
    required this.texto,
    required this.cumple,
    this.marcar = false,
  });
  final String texto;
  final bool cumple, marcar;
  @override
  Widget build(BuildContext context) {
    final color = cumple
        ? verde
        : marcar
        ? rojo
        : textoSuave;
    return Row(
      children: [
        Icon(
          marcar && !cumple ? Lucide.circleX : Lucide.circleCheck,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: letra(
              tamano: 15,
              color: color,
              alto: 1.4,
              peso: cumple || marcar ? 600 : 400,
            ),
          ),
        ),
      ],
    );
  }
}

/// Pone el punto de miles mientras se escribe: "6700" → "6.700". Recibe
/// solo dígitos (va después de [FilteringTextInputFormatter.digitsOnly]).
class FormatoMiles extends TextInputFormatter {
  const FormatoMiles();
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue nuevo,
  ) {
    final digitos = nuevo.text.replaceAll('.', '');
    final texto = conMiles(digitos);
    // El cursor queda tras la misma cantidad de dígitos que antes.
    final antes = nuevo.text
        .substring(0, nuevo.selection.end.clamp(0, nuevo.text.length))
        .replaceAll('.', '')
        .length;
    var pos = 0, vistos = 0;
    while (pos < texto.length && vistos < antes) {
      if (texto[pos] != '.') vistos++;
      pos++;
    }
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: pos),
    );
  }
}

/// "6700" → "6.700". Recibe solo dígitos.
String conMiles(String digitos) {
  final b = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    if (i > 0 && (digitos.length - i) % 3 == 0) b.write('.');
    b.write(digitos[i]);
  }
  return b.toString();
}

/// Lista desplegable (comuna, minutos, producto) con el mismo aspecto.
class CampoLista<T> extends StatelessWidget {
  const CampoLista({
    super.key,
    required this.valor,
    required this.opciones,
    required this.alCambiar,
    this.foco,
    this.invalido = false,
    this.corto = true,
    this.pista,
    this.activo = true,
  });

  /// Null si todavía no se elige nada: se ve la pista.
  final T? valor;
  final bool corto;

  /// Falso mientras falte elegir otro campo antes (se ve la pista).
  final bool activo;
  final String? pista;
  final Map<T, String> opciones;
  final ValueChanged<T> alCambiar;
  final FocusNode? foco;
  final bool invalido;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: corto ? 260 : double.infinity),
      child: DropdownButtonFormField<T>(
        initialValue: valor,
        key: ValueKey('$valor$activo'),
        // Muestra unas 6 opciones y el resto con desplazamiento.
        menuMaxHeight: 300,
        hint: pista == null
            ? null
            : Text(pista!, style: letra(color: texto, alto: 1.5)),
        disabledHint: pista == null
            ? null
            : Text(pista!, style: letra(color: textoSuave, alto: 1.5)),
        focusNode: foco,
        isExpanded: true,
        icon: const Icon(Lucide.chevronDown, size: 20, color: verdeOscuro),
        style: letra(color: texto, alto: 1.5),
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(radio),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radio),
            borderSide: const BorderSide(color: borde),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radio),
            borderSide: BorderSide(
              color: invalido ? rojo : textoSuave,
              width: invalido ? 2 : 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radio),
            borderSide: const BorderSide(color: cafe, width: 3),
          ),
        ),
        items: [
          for (final MapEntry(:key, :value) in opciones.entries)
            DropdownMenuItem(value: key, child: Text(value)),
        ],
        onChanged: !activo
            ? null
            : (v) {
                if (v == null) return;
                // Se avisa en el cuadro siguiente, ya cerrada la lista: si la
                // página cambia de alto mientras se cierra (por ejemplo, al
                // quitar un error) con la página desplazada, la accesibilidad de
                // Flutter 3.50 falla.
                WidgetsBinding.instance
                  ..addPostFrameCallback((_) => alCambiar(v))
                  ..scheduleFrame();
              },
      ),
    ),
  );
}

/// Grupo de opciones marcables con su título y error (como un fieldset).
class Grupo extends StatelessWidget {
  const Grupo({
    super.key,
    required this.titulo,
    this.error,
    required this.children,
    this.unaColumna = false,
  });
  final String titulo;
  final String? error;
  final List<Widget> children;

  /// Una opción por fila, todas del mismo ancho (textos largos).
  final bool unaColumna;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: titulo,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(titulo, style: letra(peso: 650, alto: 1.6)),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (_, medidas) {
            const minimo = 210.0, espacio = 10.0;
            final columnas = unaColumna
                ? 1
                : ((medidas.maxWidth + espacio) / (minimo + espacio))
                      .floor()
                      .clamp(1, 99);
            // Filas con la misma altura: ninguna tarjeta más alta que su
            // vecina.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i += columnas) ...[
                  if (i > 0) const SizedBox(height: espacio),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = i; j < i + columnas; j++) ...[
                          if (j > i) const SizedBox(width: espacio),
                          Expanded(
                            child: j < children.length
                                ? children[j]
                                : const SizedBox(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        if (error != null) ...[const SizedBox(height: 8), MensajeError(error)],
      ],
    ),
  );
}

/// Opción con casilla (o botón de radio dentro de un RadioGroup). Toda la
/// tarjeta se puede pulsar; la marcada se pinta en verde.
class Opcion extends StatefulWidget {
  const Opcion({
    super.key,
    required this.texto,
    required this.marcada,
    required this.alPulsar,
    this.valorRadio,
    this.icono,
    this.foco,
    this.invalido = false,
    this.simple = false,
    this.rico,
  });
  final String texto;
  final bool marcada, invalido;

  /// Texto con enlaces en lugar de [texto]. La casilla se anuncia con
  /// [texto] y los enlaces quedan aparte para los lectores de pantalla.
  final InlineSpan? rico;

  /// Sin borde ni fondo: una casilla suelta, como un filtro.
  final bool simple;
  final VoidCallback alPulsar;

  /// Si no es null, la opción es un botón de radio con este valor.
  final String? valorRadio;
  final Widget? icono;
  final FocusNode? foco;
  @override
  State<Opcion> createState() => _OpcionState();
}

class _OpcionState extends State<Opcion> {
  bool enfocada = false, encima = false;
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final control = w.valorRadio != null
        ? Radio<String>(
            value: w.valorRadio!,
            focusNode: w.foco,
            activeColor: verde,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          )
        : Checkbox(
            value: w.marcada,
            focusNode: w.foco,
            semanticLabel: w.rico == null ? null : w.texto,
            onChanged: (_) => w.alPulsar(),
            activeColor: verde,
            side: BorderSide(color: w.invalido ? rojo : textoSuave, width: 2),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => encima = true),
      onExit: (_) => setState(() => encima = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: w.alPulsar,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (f) => setState(() => enfocada = f),
          child: _semantica(
            Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: w.simple
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(radio),
                      border: Border.all(
                        color: enfocada ? cafe : Colors.transparent,
                        width: 3,
                      ),
                    )
                  : BoxDecoration(
                      color: w.marcada
                          ? verdeSuave
                          : encima
                          ? crema
                          : Colors.white,
                      borderRadius: BorderRadius.circular(radio),
                      border: Border.all(
                        color: enfocada
                            ? cafe
                            : w.marcada
                            ? verde
                            : borde,
                        width: enfocada ? 3 : 1,
                      ),
                    ),
              child: Row(
                children: [
                  SizedBox(width: 28, height: 28, child: control),
                  const SizedBox(width: 8),
                  if (w.icono != null) ...[w.icono!, const SizedBox(width: 10)],
                  Expanded(
                    child: w.rico == null
                        ? Text(w.texto, style: letra(alto: 1.4))
                        : Text.rich(w.rico!, style: letra(alto: 1.4)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Con enlaces no se funde todo en un solo nodo: cada enlace debe poder
  // abrirse por separado.
  Widget _semantica(Widget fila) =>
      widget.rico == null ? MergeSemantics(child: fila) : fila;
}

/// Fila de botones de un formulario.
class Acciones extends StatelessWidget {
  const Acciones({super.key, required this.children, this.derecha = false});
  final List<Widget> children;
  final bool derecha;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    alignment: derecha ? WrapAlignment.end : WrapAlignment.start,
    children: children,
  );
}

/// Fecha que se elige en un calendario, sin escribirla. Muestra [texto]
/// (la fecha elegida o una pista) y abre el calendario al pulsar.
class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.texto,
    required this.valor,
    required this.primera,
    required this.ultima,
    required this.alCambiar,
    this.titulo,
  });
  final String texto;
  final DateTime? valor;
  final DateTime primera, ultima;
  final ValueChanged<DateTime> alCambiar;

  /// Lo que dice el calendario arriba, por ejemplo "Desde".
  final String? titulo;

  @override
  Widget build(BuildContext context) => Boton(
    texto,
    variante: Variante.claro,
    iconoFinal: Lucide.chevronDown,
    ancho: true,
    alPulsar: () async {
      var inicial = valor ?? ultima;
      if (inicial.isAfter(ultima)) inicial = ultima;
      if (inicial.isBefore(primera)) inicial = primera;
      final elegida = await showDatePicker(
        context: context,
        initialDate: inicial,
        firstDate: primera,
        lastDate: ultima,
        initialEntryMode: DatePickerEntryMode.calendarOnly,
        helpText: titulo,
      );
      if (elegida != null) alCambiar(elegida);
    },
  );
}
