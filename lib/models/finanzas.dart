/// Saldo, retiros de fondos y cuenta de abono del comercio (RF-06, RF-14 y
/// RF-15). Los datos bancarios llegan enmascarados y solo viven en memoria.
library;

import 'publicacion.dart' show VentanaRetiro;

const tiposCuenta = {
  'CORRIENTE': 'Cuenta corriente',
  'VISTA': 'Cuenta vista',
  'AHORRO': 'Cuenta de ahorro',
  'CUENTA_RUT': 'CuentaRUT',
};

/// Insignias de fondos de la SRS.
const estadosRetiroFondos = {
  'EN_TRANSFERENCIA': 'En transferencia',
  'TRANSFERIDO': 'Transferido',
  'FALLIDO_REVERTIDO': 'Falló · Devuelto al saldo',
};

class CuentaAbono {
  const CuentaAbono({
    required this.titular,
    required this.banco,
    required this.tipoCuenta,
    required this.numeroEnmascarado,
  });
  final String titular, banco, tipoCuenta, numeroEnmascarado;

  /// "Cuenta corriente ****4821".
  String get resumen =>
      '${tiposCuenta[tipoCuenta] ?? tipoCuenta} $numeroEnmascarado';

  factory CuentaAbono.fromJson(Map<String, dynamic> j) => CuentaAbono(
    titular: j['titular'] as String,
    banco: j['banco'] as String,
    tipoCuenta: j['tipoCuenta'] as String,
    numeroEnmascarado: j['numeroEnmascarado'] as String,
  );
}

/// Lo que se envía al registrar la cuenta. No se guarda en el navegador.
class DatosCuentaAbono {
  const DatosCuentaAbono({
    required this.titular,
    required this.rutTitular,
    required this.banco,
    required this.tipoCuenta,
    required this.numeroCuenta,
  });
  final String titular, rutTitular, banco, tipoCuenta, numeroCuenta;
  Map<String, dynamic> toJson() => {
    'titular': titular,
    'rutTitular': rutTitular,
    'banco': banco,
    'tipoCuenta': tipoCuenta,
    'numeroCuenta': numeroCuenta,
  };
}

class Saldo {
  const Saldo({
    required this.enCustodia,
    required this.disponible,
    required this.enTransferencia,
    required this.totalTransferido,
    required this.umbralRetiro,
    required this.retiroHabilitado,
    this.cuentaAbono,
  });
  final int enCustodia, disponible, enTransferencia, totalTransferido;
  final int umbralRetiro;
  final bool retiroHabilitado;
  final CuentaAbono? cuentaAbono;

  factory Saldo.fromJson(Map<String, dynamic> j) => Saldo(
    enCustodia: (j['enCustodia'] as num).toInt(),
    disponible: (j['disponible'] as num).toInt(),
    enTransferencia: (j['enTransferencia'] as num).toInt(),
    totalTransferido: (j['totalTransferido'] as num).toInt(),
    umbralRetiro: (j['umbralRetiro'] as num).toInt(),
    retiroHabilitado: j['retiroHabilitado'] as bool,
    cuentaAbono: j['cuentaAbono'] == null
        ? null
        : CuentaAbono.fromJson(j['cuentaAbono']),
  );
}

class IntentoTransferencia {
  const IntentoTransferencia(this.intento, this.ejecutadoEn, this.resultado);
  final int intento;
  final DateTime ejecutadoEn;

  /// ACEPTADA, RECHAZADA o SIN_RESPUESTA.
  final String resultado;
}

class RetiroFondos {
  const RetiroFondos({
    required this.retiroFondosId,
    required this.monto,
    required this.estado,
    required this.cuentaDestino,
    required this.solicitadoEn,
    this.transferidoEn,
    required this.intentos,
  });
  final String retiroFondosId, estado;
  final int monto;
  final CuentaAbono cuentaDestino;
  final DateTime solicitadoEn;
  final DateTime? transferidoEn;
  final List<IntentoTransferencia> intentos;

  factory RetiroFondos.fromJson(Map<String, dynamic> j) => RetiroFondos(
    retiroFondosId: j['retiroFondosId'] as String,
    monto: (j['monto'] as num).toInt(),
    estado: j['estado'] as String,
    cuentaDestino: CuentaAbono.fromJson(j['cuentaDestino']),
    solicitadoEn: DateTime.parse(j['solicitadoEn'] as String),
    transferidoEn: j['transferidoEn'] == null
        ? null
        : DateTime.parse(j['transferidoEn'] as String),
    intentos: [
      for (final i in j['intentos'] as List? ?? const [])
        IntentoTransferencia(
          (i['intento'] as num).toInt(),
          DateTime.parse(i['ejecutadoEn'] as String),
          i['resultado'] as String,
        ),
    ],
  );
}

class PaginaRetirosFondos {
  const PaginaRetirosFondos(this.items, this.totalPaginas);
  final List<RetiroFondos> items;
  final int totalPaginas;

  factory PaginaRetirosFondos.fromJson(Map<String, dynamic> j) =>
      PaginaRetirosFondos([
        for (final r in j['items'] as List) RetiroFondos.fromJson(r),
      ], ((j['meta'] as Map)['totalPages'] as num).toInt());
}

/// Tipos de movimiento de fondos (RF-14).
const tiposMovimiento = {
  'VENTA': 'Venta',
  'LIBERACION': 'Liberación por retiro',
  'COMPENSACION_NO_RETIRO': 'Compensación por no retiro',
  'TRANSFERENCIA': 'Transferencia a tu cuenta',
  'REVERSA_TRANSFERENCIA': 'Transferencia devuelta',
};

/// Estados de fondos de RF-26.
const estadosFondos = {
  'EN_CUSTODIA': 'En custodia',
  'DISPONIBLE': 'Disponible',
  'EN_TRANSFERENCIA': 'En transferencia',
  'TRANSFERIDO': 'Transferido',
  'REEMBOLSADO': 'Reembolsado',
};

class Movimiento {
  const Movimiento({
    required this.movimientoId,
    required this.fecha,
    required this.tipo,
    required this.monto,
    required this.estadoFondos,
    this.numeroPedido,
  });
  final String movimientoId, tipo, estadoFondos;
  final DateTime fecha;

  /// Positivo si entra al saldo; negativo si sale.
  final int monto;
  final String? numeroPedido;

  factory Movimiento.fromJson(Map<String, dynamic> j) => Movimiento(
    movimientoId: j['movimientoId'] as String,
    fecha: DateTime.parse(j['fecha'] as String),
    tipo: j['tipo'] as String,
    monto: (j['monto'] as num).toInt(),
    estadoFondos: j['estadoFondos'] as String,
    numeroPedido: j['numeroPedido'] as String?,
  );
}

class PaginaMovimientos {
  const PaginaMovimientos(this.items, this.totalPaginas);
  final List<Movimiento> items;
  final int totalPaginas;

  factory PaginaMovimientos.fromJson(Map<String, dynamic> j) =>
      PaginaMovimientos([
        for (final m in j['items'] as List) Movimiento.fromJson(m),
      ], ((j['meta'] as Map)['totalPages'] as num).toInt());
}

/// Pedido pagado que se retira hoy (lista del Resumen, RF-12).
class PedidoPendiente {
  const PedidoPendiente({
    required this.pedidoId,
    required this.numeroPedido,
    required this.vecinoNombre,
    required this.cantidadBolsas,
    required this.total,
    required this.ventana,
  });
  final String pedidoId, numeroPedido, vecinoNombre;
  final int cantidadBolsas, total;
  final VentanaRetiro ventana;

  factory PedidoPendiente.fromJson(Map<String, dynamic> j) => PedidoPendiente(
    pedidoId: j['pedidoId'] as String,
    numeroPedido: j['numeroPedido'] as String,
    vecinoNombre: j['vecinoNombre'] as String,
    cantidadBolsas: (j['cantidadBolsas'] as num).toInt(),
    total: (j['total'] as num).toInt(),
    ventana: VentanaRetiro.fromJson(j['ventana']),
  );
}

/// Resumen de lunes a domingo, hora de Chile (RF-12, RD-11).
class ResumenSemanal {
  const ResumenSemanal({
    required this.semanaInicio,
    required this.semanaFin,
    required this.ingresos,
    required this.retiros,
    required this.montoRetiros,
    required this.compensaciones,
    required this.montoPedidosNoRetirados,
    required this.montoCompensaciones,
    required this.vendidas,
    required this.retiradas,
    required this.noRetiradas,
    required this.pendientesHoy,
  });
  final DateTime semanaInicio, semanaFin;

  /// 100 % de los retiros validados + 70 % de los no retiros liquidados.
  final int ingresos, retiros, montoRetiros, compensaciones;
  final int montoPedidosNoRetirados, montoCompensaciones;
  final int vendidas, retiradas, noRetiradas;
  final List<PedidoPendiente> pendientesHoy;

  factory ResumenSemanal.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => (v as num).toInt();
    final r = j['retirosValidados'] as Map<String, dynamic>;
    final c = j['compensacionesNoRetiro'] as Map<String, dynamic>;
    return ResumenSemanal(
      semanaInicio: DateTime.parse(j['semanaInicio'] as String),
      semanaFin: DateTime.parse(j['semanaFin'] as String),
      ingresos: n(j['ingresosBrutosLiberados']),
      retiros: n(r['cantidad']),
      montoRetiros: n(r['montoLiberado']),
      compensaciones: n(c['cantidad']),
      montoPedidosNoRetirados: n(c['montoPedidos']),
      montoCompensaciones: n(c['montoLiberado']),
      vendidas: n(j['bolsasVendidas']),
      retiradas: n(j['bolsasRetiradas']),
      noRetiradas: n(j['bolsasNoRetiradas']),
      pendientesHoy: [
        for (final p in j['retirosPendientesHoy'] as List)
          PedidoPendiente.fromJson(p),
      ],
    );
  }
}
