/// Perfil del local (RF-06, P-20).
library;

import 'finanzas.dart';

const estadosCuenta = {
  'PENDIENTE_VERIFICACION': 'Pendiente de verificación',
  'ACTIVA': 'Activa',
  'BLOQUEADA_TEMPORAL': 'Bloqueada temporalmente',
};

class PerfilLocal {
  const PerfilLocal({
    required this.rutComercial,
    required this.nombreComercial,
    required this.direccion,
    required this.comuna,
    required this.telefonoContacto,
    required this.horaCierre,
    required this.inicioRetiro,
    required this.finRetiro,
    required this.estado,
    this.cuentaAbono,
  });
  final String rutComercial, nombreComercial, direccion, comuna;
  final String telefonoContacto, horaCierre, inicioRetiro, finRetiro, estado;
  final CuentaAbono? cuentaAbono;

  factory PerfilLocal.fromJson(Map<String, dynamic> j) {
    final h = j['horarioHabitualRetiro'] as Map<String, dynamic>;
    return PerfilLocal(
      rutComercial: j['rutComercial'] as String,
      nombreComercial: j['nombreComercial'] as String,
      direccion: j['direccion'] as String,
      comuna: j['comuna'] as String,
      telefonoContacto: j['telefonoContacto'] as String,
      horaCierre: j['horaCierre'] as String,
      inicioRetiro: h['inicio'] as String,
      finRetiro: h['fin'] as String,
      estado: j['estado'] as String,
      cuentaAbono: j['cuentaAbono'] == null
          ? null
          : CuentaAbono.fromJson(j['cuentaAbono']),
    );
  }
}
