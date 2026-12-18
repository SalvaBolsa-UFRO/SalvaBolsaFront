import '../../../models/plantilla.dart';
import '../../../services/formato.dart';

const maxNombre = 60, maxDescripcion = 200;

/// Lo que está escrito en pantalla. El valor es texto hasta validarlo.
class FormularioProducto {
  FormularioProducto({
    this.nombre = '',
    this.categoria,
    this.descripcion = '',
    List<String>? alergenos,
    this.valor = '',
  }) : alergenos = alergenos ?? [];

  factory FormularioProducto.de(Plantilla p) => FormularioProducto(
    nombre: p.nombre,
    categoria: p.categoria,
    descripcion: p.descripcionContenido,
    alergenos: [...p.alergenos],
    valor: p.valorReferencia.toString(),
  );

  String nombre, descripcion, valor;
  String? categoria;
  List<String> alergenos;
}

/// "Sin alérgenos declarados" no se combina con otros.
List<String> alternarAlergeno(List<String> elegidos, String alergeno) {
  if (elegidos.contains(alergeno)) {
    return [...elegidos.where((a) => a != alergeno)];
  }
  if (alergeno == sinAlergenos) return [alergeno];
  return [...elegidos.where((a) => a != sinAlergenos), alergeno];
}

/// Errores de cada campo y, si no hay ninguno, los datos listos para enviar.
({Map<String, String> errores, DatosPlantilla? datos}) validarProducto(
  FormularioProducto f,
) {
  final errores = <String, String>{};
  final nombre = revisarTexto(f.nombre, maxNombre, 'Escribe un nombre.');
  final descripcion = revisarTexto(
    f.descripcion,
    maxDescripcion,
    'Describe qué puede traer la bolsa.',
  );
  final valor = leerPesos(f.valor);
  if (nombre != null) errores['nombre'] = nombre;
  if (f.categoria == null) errores['categoria'] = 'Elige una categoría.';
  if (descripcion != null) errores['descripcion'] = descripcion;
  if (f.alergenos.isEmpty) {
    errores['alergenos'] = 'Marca los alérgenos o "Sin alérgenos declarados".';
  }
  if (valor == null) {
    errores['valor'] = 'Escribe un valor entero mayor que 0. Ejemplo: 9.500.';
  }
  if (errores.isNotEmpty) return (errores: errores, datos: null);
  return (
    errores: errores,
    datos: DatosPlantilla(
      nombre: f.nombre.trim(),
      categoria: f.categoria!,
      descripcionContenido: f.descripcion.trim(),
      alergenos: f.alergenos,
      valorReferencia: valor!,
    ),
  );
}
