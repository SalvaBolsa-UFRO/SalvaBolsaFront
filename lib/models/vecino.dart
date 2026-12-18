/// Perfil y métricas del vecino (#27, #28 y #42).
library;

const comunas = {'TEMUCO': 'Temuco', 'PADRE_LAS_CASAS': 'Padre Las Casas'};

const canales = {
  'PUSH': 'Aplicación móvil',
  'EMAIL': 'Correo electrónico',
  'SMS': 'Mensaje de texto (SMS)',
};

class Preferencias {
  const Preferencias(this.anticipacionRecordatorioMin, this.canales);

  /// Minutos antes de que empiece el horario de retiro.
  final int anticipacionRecordatorioMin;
  final List<String> canales;

  Map<String, Object> toJson() => {
    'anticipacionRecordatorioMin': anticipacionRecordatorioMin,
    'canales': canales,
  };
}

class Perfil {
  const Perfil({
    required this.usuarioId,
    required this.nombre,
    required this.email,
    this.emailPendienteVerificacion,
    required this.telefono,
    required this.comuna,
    this.barrio,
    required this.preferencias,
  });
  final String usuarioId, nombre, email, telefono, comuna;

  /// Correo nuevo que aún no se confirma.
  final String? emailPendienteVerificacion, barrio;
  final Preferencias preferencias;

  factory Perfil.fromJson(Map<String, dynamic> j) {
    final p = j['preferencias'] as Map<String, dynamic>;
    return Perfil(
      usuarioId: j['usuarioId'] as String,
      nombre: j['nombre'] as String,
      email: j['email'] as String,
      emailPendienteVerificacion: j['emailPendienteVerificacion'] as String?,
      telefono: j['telefono'] as String,
      comuna: j['comuna'] as String,
      barrio: j['barrio'] as String?,
      preferencias: Preferencias(
        (p['anticipacionRecordatorioMin'] as num).toInt(),
        [for (final c in p['canales'] as List) c as String],
      ),
    );
  }
}

class Metricas {
  const Metricas(this.bolsasRescatadas, this.ahorroAcumulado);
  final int bolsasRescatadas;

  /// Pesos chilenos, sin decimales.
  final int ahorroAcumulado;

  factory Metricas.fromJson(Map<String, dynamic> j) => Metricas(
    (j['bolsasRescatadas'] as num).toInt(),
    (j['ahorroAcumulado'] as num).toInt(),
  );
}
