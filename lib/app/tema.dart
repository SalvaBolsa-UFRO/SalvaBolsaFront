import 'package:material_ui/material_ui.dart';

// Colores de SalvaBolsa. Son los mismos de la web anterior.
const verdeOscuro = Color(0xff012d1d),
    verde = Color(0xff1b4332),
    verdeSuave = Color(0xffdcefe3),
    naranja = Color(0xffffb74d),
    naranjaFuerte = Color(0xffffa726),
    cafe = Color(0xff7a4d00),
    crema = Color(0xfffbf9f4),
    arena = Color(0xfff2efe7),
    rojo = Color(0xffa3211b),
    texto = Color(0xff1b1c19),
    textoSuave = Color(0xff55605a),
    borde = Color(0xffd5d8d1);

const anchoPagina = 1184.0, radio = 12.0, radioGrande = 20.0;

/// Estilo de letra. Las dos letras son variables: el grosor se fija con wght.
TextStyle letra({
  double tamano = 16,
  double peso = 400,
  Color? color,
  double? alto,
  bool titulo = false,
  TextDecoration? decoracion,
}) => TextStyle(
  fontFamily: titulo ? 'Playfair Display' : 'Work Sans',
  fontSize: tamano,
  fontWeight: FontWeight.values[(peso / 100).round().clamp(1, 9) - 1],
  fontVariations: [FontVariation.weight(peso)],
  // Playfair trae números de estilo antiguo; la web anterior los alineaba.
  fontFeatures: titulo ? const [FontFeature.liningFigures()] : null,
  letterSpacing: 0,
  height: alto,
  color: color,
  decoration: decoracion,
  decorationColor: color,
);

/// Aspecto común de los botones y enlaces: sin onda al pulsar y con borde
/// café al enfocarlos con el teclado.
ButtonStyle estiloBoton({
  Color? fondo,
  Color? fondoEncima,
  Color color = verdeOscuro,
  Color? colorEncima,
  Color? linea,
  double peso = 650,
  double tamano = 16,
  double alto = 48,
  double radioBorde = radio,
  EdgeInsetsGeometry relleno = const EdgeInsets.symmetric(
    horizontal: 24,
    vertical: 12,
  ),
  AlignmentGeometry alineacion = Alignment.center,
  TextDecoration? decoracion,
}) {
  T segun<T>(Set<WidgetState> s, T normal, T? encima) =>
      s.contains(WidgetState.hovered) && encima != null ? encima : normal;
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(44, alto)),
    padding: WidgetStatePropertyAll(relleno),
    alignment: alineacion,
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => segun(s, fondo ?? Colors.transparent, fondoEncima),
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => segun(s, color, colorEncima),
    ),
    iconColor: WidgetStateProperty.resolveWith(
      (s) => segun(s, color, colorEncima),
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    side: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.focused)
          ? const BorderSide(color: cafe, width: 3)
          : linea == null
          ? BorderSide.none
          : BorderSide(color: linea),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioBorde)),
    ),
    textStyle: WidgetStatePropertyAll(
      letra(tamano: tamano, peso: peso, alto: 1.4, decoracion: decoracion),
    ),
    elevation: const WidgetStatePropertyAll(0),
    iconSize: const WidgetStatePropertyAll(20),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
    splashFactory: NoSplash.splashFactory,
    mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
  );
}

TextTheme _sinEspacios(TextTheme base) {
  TextStyle? ajustar(TextStyle? s) =>
      s?.copyWith(fontFamily: 'Work Sans', letterSpacing: 0, color: texto);
  return base.copyWith(
    displayLarge: ajustar(base.displayLarge),
    displayMedium: ajustar(base.displayMedium),
    displaySmall: ajustar(base.displaySmall),
    headlineLarge: ajustar(base.headlineLarge),
    headlineMedium: ajustar(base.headlineMedium),
    headlineSmall: ajustar(base.headlineSmall),
    titleLarge: ajustar(base.titleLarge),
    titleMedium: ajustar(base.titleMedium),
    titleSmall: ajustar(base.titleSmall),
    bodyLarge: ajustar(base.bodyLarge),
    bodyMedium: letra(alto: 1.6, color: texto),
    bodySmall: ajustar(base.bodySmall),
    labelLarge: ajustar(base.labelLarge),
    labelMedium: ajustar(base.labelMedium),
    labelSmall: ajustar(base.labelSmall),
  );
}

final tema = () {
  final base = ThemeData(
    fontFamily: 'Work Sans',
    colorScheme: ColorScheme.fromSeed(seedColor: verdeOscuro)
        .copyWith(primary: verdeOscuro, surface: crema, onSurface: texto),
  );
  final boton = estiloBoton();
  return base.copyWith(
    scaffoldBackgroundColor: crema,
    textTheme: _sinEspacios(base.textTheme),
    splashFactory: NoSplash.splashFactory,
    hoverColor: Colors.transparent,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textButtonTheme: TextButtonThemeData(style: boton),
    filledButtonTheme: FilledButtonThemeData(style: boton),
    outlinedButtonTheme: OutlinedButtonThemeData(style: boton),
    iconTheme: const IconThemeData(color: verdeOscuro, size: 20),
    textSelectionTheme: const TextSelectionThemeData(
      selectionColor: verdeSuave,
    ),
  );
}();

/// Título de página o de sección, con su nivel para los lectores de pantalla.
class Titulo extends StatelessWidget {
  const Titulo(
    this.texto, {
    this.tamano = 40,
    this.nivel = 1,
    this.color = verdeOscuro,
    this.alto = 1.2,
    this.alineacion,
    super.key,
  });
  final String texto;
  final int nivel;
  final Color color;
  final double tamano, alto;
  final TextAlign? alineacion;
  @override
  Widget build(BuildContext context) =>
      // En el teléfono la barra superior ya muestra el título de la página.
      nivel == 1 && TituloPantalla.de(context) == texto
      ? const SizedBox.shrink()
      : Semantics(
          container: true,
          header: true,
          headingLevel: nivel,
          child: Text(
            texto,
            textAlign: alineacion,
            style: letra(
              titulo: true,
              tamano: tamano,
              peso: 700,
              alto: alto,
              color: color,
            ),
          ),
        );
}

/// Título que ya muestra la barra superior del teléfono.
class TituloPantalla extends InheritedWidget {
  const TituloPantalla({super.key, required this.texto, required super.child});
  final String texto;
  static String? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TituloPantalla>()?.texto;
  @override
  bool updateShouldNotify(TituloPantalla anterior) => anterior.texto != texto;
}
