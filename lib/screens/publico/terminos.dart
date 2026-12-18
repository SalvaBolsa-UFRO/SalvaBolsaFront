import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/rutas.dart';
import '../../app/tema.dart';
import '../../widgets/formulario.dart';
import '../../widgets/iconos.dart';

/// Versión del documento. Es la que el backend guarda en el consentimiento
/// de cada cuenta (`VERSION_DOCUMENTO`); si el texto cambia, cambian las dos.
const versionTerminos = '1.0';
const vigenciaTerminos = '18 de diciembre de 2026';

/// Correo para ejercer los derechos sobre los datos y pedir la eliminación
/// de la cuenta.
const correoPrivacidad = 'privacidad@salvabolsa.cl';

typedef Apartado = (String titulo, List<String> parrafos);

/// Texto de los términos de uso y la política de privacidad (RF-01, RF-02,
/// RNF-39), según la Ley N.º 19.628 sobre protección de la vida privada y
/// sus modificaciones.
const apartadosTerminos = <Apartado>[
  (
    '1. Qué es SalvaBolsa',
    [
      'SalvaBolsa es una plataforma web y móvil que conecta a comercios de '
          'barrio de Temuco y Padre Las Casas con vecinos que rescatan sus '
          'excedentes del día en bolsas sorpresa por categoría, a precio de '
          'remate. Al crear una cuenta aceptas estos términos de uso y esta '
          'política de privacidad.',
    ],
  ),
  (
    '2. Términos de uso',
    [
      'Debes ser mayor de 18 años y entregar datos verdaderos. Tu cuenta es '
          'personal: cuida tu contraseña y no la compartas.',
      'Una bolsa queda reservada en tu carrito por 10 minutos, o hasta el '
          'límite de retiro si llega antes, y puedes reservar como máximo 3 a '
          'la vez. Una compra pagada es definitiva: no la puede cancelar el '
          'vecino ni el comercio.',
      'Si el vecino no retira dentro de la ventana de retiro, al cierre del '
          'local el 70 % del pago queda para el comercio y el 30 % se le '
          'devuelve al vecino.',
      'El comercio es responsable de lo que pone en sus bolsas: que sea apto '
          'para el consumo, que respete la declaración sanitaria que acepta al '
          'publicar y que la categoría y los alérgenos informados sean '
          'correctos.',
      'Podemos bloquear una cuenta que se use para fraude, suplantación o '
          'para dañar a otras personas o a la plataforma.',
    ],
  ),
  (
    '3. Qué datos guardamos',
    [
      'De cada cuenta: nombre, correo, celular y tu contraseña, que '
          'guardamos cifrada de forma que nadie puede leerla.',
      'Del vecino: comuna y barrio de búsqueda, preferencias de avisos y su '
          'historial de compras y retiros.',
      'Del comercio: RUT comercial, credencial comercial habilitante, nombre '
          'comercial, dirección de retiro y su ubicación en el mapa, teléfono '
          'de contacto, horarios y la cuenta de abono, que se guarda cifrada y '
          'se muestra solo con sus últimos 4 dígitos.',
      'Ubicación aproximada: si das permiso, usamos la ubicación de tu '
          'teléfono o navegador en el momento de buscar, solo para mostrarte '
          'las bolsas más cercanas. No la guardamos; sin permiso, buscamos '
          'por tu comuna.',
      'No recibimos ni guardamos los datos de tu tarjeta: el pago lo procesa '
          'la pasarela de pago.',
    ],
  ),
  (
    '4. Para qué los usamos',
    [
      'Para crear y verificar tu cuenta, mostrarte bolsas cercanas, procesar '
          'tus compras y reembolsos, emitir y validar la credencial de retiro, '
          'enviarte los avisos que elegiste, pagar al comercio lo que le '
          'corresponde y mantener un registro de cada operación para resolver '
          'reclamos y prevenir fraudes.',
      'No vendemos ni cedemos tus datos. Al validar un retiro, el comercio '
          've solo tu nombre abreviado y el número del pedido. La pasarela de '
          'pago recibe solo lo necesario para cobrar o reembolsar.',
    ],
  ),
  (
    '5. Cuánto tiempo los guardamos',
    [
      'Mientras tu cuenta esté activa. Cuando la eliminas, borramos o '
          'anonimizamos tus datos personales en un plazo máximo de 30 días '
          'corridos.',
      'Solo conservamos lo que la ley nos obliga a guardar: el registro de '
          'operaciones (compras, pagos, reembolsos y transferencias) por al '
          'menos 12 meses, y los antecedentes contables y tributarios durante '
          'el plazo legal. También guardamos la constancia de que aceptaste '
          'estos términos.',
    ],
  ),
  (
    '6. Tus derechos',
    [
      'Según la Ley N.º 19.628 y sus modificaciones, puedes pedir acceso a '
          'tus datos, rectificarlos, suprimirlos, oponerte a su tratamiento, '
          'recibirlos en un formato portable y pedir su bloqueo. También '
          'puedes retirar en cualquier momento el permiso de ubicación desde '
          'tu teléfono o navegador.',
      'Puedes corregir tu nombre, celular, correo, comuna y preferencias '
          'desde tu perfil. Para lo demás, escríbenos a $correoPrivacidad '
          'desde el correo de tu cuenta. Te responderemos en un plazo máximo '
          'de 30 días corridos.',
    ],
  ),
  (
    '7. Cómo eliminar tu cuenta',
    [
      'Escribe a $correoPrivacidad desde el correo de tu cuenta con el asunto '
          '«Eliminar mi cuenta». Te pediremos confirmar la solicitud y te '
          'avisaremos por correo cuando esté eliminada.',
      'Antes de eliminarla, debes retirar las bolsas que ya pagaste. Si eres '
          'comercio, no puedes tener bolsas vendidas por retirar ni un retiro '
          'de fondos en curso, y tu saldo disponible se transfiere a tu cuenta '
          'de abono.',
    ],
  ),
  (
    '8. Cambios en este documento',
    [
      'Si cambiamos estos términos, publicaremos la nueva versión en esta '
          'página y te avisaremos por correo antes de que empiece a regir.',
    ],
  ),
];

/// Términos de uso y política de privacidad (RNF-39). Es pública.
class PaginaTerminos extends StatelessWidget {
  const PaginaTerminos({super.key});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Titulo('Términos de uso y privacidad', tamano: tamanoTitulo(context)),
          const Bajada(
            'Versión $versionTerminos, vigente desde el $vigenciaTerminos.',
          ),
          for (final (titulo, parrafos) in apartadosTerminos) ...[
            const SizedBox(height: 28),
            Titulo(titulo, tamano: 22, nivel: 2),
            for (final parrafo in parrafos) ...[
              const SizedBox(height: 10),
              SelectableText(parrafo, style: letra(alto: 1.6)),
            ],
          ],
        ],
      ),
    ),
  );
}

/// Abre los términos sin perder el formulario a medio llenar: en la web, en
/// otra pestaña; en el teléfono, en una pantalla encima que se cierra con la
/// equis o con Atrás. Las pruebas la reemplazan.
Future<void> Function(BuildContext context) abrirTerminos = _abrirTerminos;

Future<void> _abrirTerminos(BuildContext context) async {
  if (kIsWeb) {
    await launchUrl(
      Uri.base.resolve(rutaTerminos),
      webOnlyWindowName: '_blank',
    );
  } else {
    await mostrarTerminos(context);
  }
}

/// Pantalla de los términos encima de la actual, sin cambiar de página.
Future<void> mostrarTerminos(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          backgroundColor: crema,
          appBar: AppBar(
            backgroundColor: crema,
            surfaceTintColor: crema,
            leading: IconButton(
              tooltip: 'Cerrar',
              icon: const Icon(Lucide.x, color: verdeOscuro),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: const SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: PaginaTerminos(),
            ),
          ),
        ),
      ),
    );
