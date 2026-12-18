import '../../../models/finanzas.dart';
import '../../../services/formato.dart';

/// Campos del formulario de la cuenta de abono, en el orden de la página.
const camposCuenta = ['titular', 'rut', 'banco', 'tipo', 'numero'];
const maxTextoCuenta = 100;

/// Bancos e instituciones de Chile que abren cuentas para abonos, con otros
/// nombres por los que se los busca. El contrato recibe el nombre como texto.
const bancosChile = <String, String>{
  'Banco BICE': '',
  'Banco BTG Pactual Chile': 'btg',
  'Banco Consorcio': '',
  'Banco de Chile': 'edwards citi',
  'Banco de Crédito e Inversiones': 'bci',
  'Banco del Estado de Chile': 'bancoestado cuentarut cuenta rut',
  'Banco Falabella': 'cmr',
  'Banco Internacional': '',
  'Banco Itaú Chile': 'itau corpbanca',
  'Banco Ripley': '',
  'Banco Santander-Chile': 'santander',
  'Banco Security': '',
  'Coopeuch': 'cooperativa',
  'HSBC Bank (Chile)': 'hsbc',
  'Scotiabank Chile': 'scotiabank bbva',
};

String _sinTildes(String texto) => texto
    .toLowerCase()
    .replaceAll(RegExp('[áà]'), 'a')
    .replaceAll(RegExp('[éè]'), 'e')
    .replaceAll(RegExp('[íì]'), 'i')
    .replaceAll(RegExp('[óò]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u');

/// Bancos que calzan con lo escrito, sin importar tildes ni mayúsculas.
/// Vacío muestra todos.
List<String> filtrarBancos(String escrito) {
  final buscado = _sinTildes(escrito.trim());
  return [
    for (final MapEntry(key: nombre, value: otros) in bancosChile.entries)
      if (buscado.isEmpty || _sinTildes('$nombre $otros').contains(buscado))
        nombre,
  ];
}

/// Errores por campo y, si no hay, los datos listos para el contrato.
({Map<String, String> errores, DatosCuentaAbono? datos}) validarCuenta({
  required String titular,
  required String rut,
  required String banco,
  required String? tipo,
  required String numero,
}) {
  final rutLimpio = leerRut(rut);
  final numeroLimpio = numero.replaceAll(RegExp(r'[\s-]'), '');
  final errores = <String, String>{
    'titular': ?revisarTexto(
      titular,
      maxTextoCuenta,
      'Escribe el nombre del titular.',
    ),
    if (rut.trim().isEmpty)
      'rut': 'Escribe el RUT del titular.'
    else if (rutLimpio == null)
      'rut':
          'Revisa el RUT: debe ser como 76543210-3, con su dígito '
          'verificador correcto.',
    if (banco.trim().isEmpty)
      'banco': 'Elige el banco.'
    else if (!bancosChile.containsKey(banco.trim()))
      'banco': 'Elige un banco de la lista.',
    if (tipo == null) 'tipo': 'Elige el tipo de cuenta.',
    if (!RegExp(r'^\d{6,20}$').hasMatch(numeroLimpio))
      'numero': 'Escribe solo números, entre 6 y 20 dígitos.',
  };
  if (errores.isNotEmpty) return (errores: errores, datos: null);
  return (
    errores: errores,
    datos: DatosCuentaAbono(
      titular: titular.trim(),
      rutTitular: rutLimpio!,
      banco: banco.trim(),
      tipoCuenta: tipo!,
      numeroCuenta: numeroLimpio,
    ),
  );
}
