import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Backend en memoria con las reglas del contrato que usa M4.
class ApiFalsa {
  final plantillas = <String, Map<String, dynamic>>{};

  /// Borradores de "Crear una bolsa similar" por publicación. "ajena" es de
  /// otro comercio e "invalido" no es un id válido.
  final similares = <String, Map<String, dynamic>>{};
  final perfiles = <String, Map<String, dynamic>>{
    'VECINO': {
      'usuarioId': 'v1',
      'nombre': 'Camila Rojas',
      'email': 'camila@example.invalid',
      'telefono': '+56912345678',
      'comuna': 'TEMUCO',
      'barrio': 'Barrio Uno',
      'preferencias': {
        'anticipacionRecordatorioMin': 30,
        'canales': ['EMAIL'],
      },
    },
  };

  /// Bolsas de Descubrir (#25) y la hora del servidor que se informa.
  final cercanas = <Map<String, dynamic>>[];

  /// Detalle público (#26) por publicación. Si falta, se arma desde la
  /// bolsa de Descubrir con el mismo id.
  final detalles = <String, Map<String, dynamic>>{};
  String horaServidor = '2026-12-04T17:05:00-03:00';
  final pedidos = <http.Request>[];

  /// Pedidos del vecino (#41), del más reciente al más antiguo.
  final rescates = <Map<String, dynamic>>[];
  final minutosHabilitados = {15, 30, 60};
  int siguiente = 1;
  Map<String, Object>? fallo; // Si no es null, toda llamada responde esto.
  bool sinConexion = false; // Si es true, toda llamada falla sin respuesta.

  http.Response _json(Object? cuerpo, [int estado = 200]) => http.Response(
    jsonEncode(cuerpo),
    estado,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _error(int estado, String codigo, String mensaje) =>
      _json({'code': codigo, 'message': mensaje, 'details': []}, estado);

  late final cliente = MockClient((r) async {
    pedidos.add(r);
    if (sinConexion) throw http.ClientException('Sin conexión', r.url);
    if (fallo != null) {
      return _error(
        fallo!['estado'] as int,
        'ERROR',
        fallo!['mensaje'] as String,
      );
    }
    // La web usa /api/v1 por defecto; las reglas de abajo no lo repiten.
    final ruta = r.url.path.replaceFirst('/api/v1', '');
    final cuerpo = r.body.isEmpty ? null : jsonDecode(r.body);
    final ahora = DateTime.utc(2026, 12, 4, 17, 5).toIso8601String();

    if (ruta == '/vecinos/me' && r.method == 'GET') {
      return _json(perfiles['VECINO']);
    }
    if (ruta == '/vecinos/me' && r.method == 'PATCH') {
      final cambios = cuerpo as Map<String, dynamic>;
      final pref = cambios['preferencias'] as Map?;
      if (pref != null &&
          !minutosHabilitados.contains(pref['anticipacionRecordatorioMin'])) {
        return _error(
          422,
          'RECORDATORIO_NO_HABILITADO',
          'Esa anticipación no está disponible.',
        );
      }
      perfiles['VECINO']!.addAll(cambios);
      return _json(perfiles['VECINO']);
    }
    if (ruta == '/vecinos/me/metricas') {
      return _json({'bolsasRescatadas': 7, 'ahorroAcumulado': 15990});
    }

    final compra = _compra(r, ruta, cuerpo);
    if (compra != null) return compra;

    if (ruta == '/vecinos/me/pedidos') {
      final q = r.url.queryParameters;
      const activos = {'RESERVADA', 'CONFIRMADA'};
      final estado = q['estado'];
      final lista = [
        for (final p in rescates)
          if ((q['grupo'] == 'ACTIVOS') == activos.contains(p['estado']) &&
              (estado == null || p['estado'] == estado))
            p,
      ];
      final page = int.parse(q['page']!), size = int.parse(q['size']!);
      return _json({
        'items': lista.skip(page * size).take(size).toList(),
        'meta': {
          'page': page,
          'size': size,
          'totalItems': lista.length,
          'totalPages': (lista.length + size - 1) ~/ size,
        },
      });
    }

    final similar = RegExp(r'^/comercios/me/publicaciones/([^/]+)/similar$')
        .firstMatch(ruta);
    if (similar != null) {
      final id = similar[1]!;
      if (id == 'invalido') {
        return _error(400, 'VALIDACION_ESQUEMA', 'Id inválido.');
      }
      if (id == 'ajena') {
        return _error(403, 'RECURSO_AJENO', 'Es de otro comercio.');
      }
      final b = similares[id];
      return b == null
          ? _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.')
          : _json(b);
    }

    if (ruta == '/publicaciones/cercanas') return _cercanas(r);
    final detalle = RegExp(r'^/publicaciones/([^/]+)$').firstMatch(ruta);
    if (detalle != null && r.method == 'GET') {
      final id = Uri.decodeComponent(detalle[1]!);
      if (id == 'invalido') {
        return _error(400, 'VALIDACION_ESQUEMA', 'Id inválido.');
      }
      final propio = detalles[id];
      if (propio != null) return _json(propio);
      final oferta = cercanas.where((b) => b['publicacionId'] == id);
      return oferta.isEmpty
          ? _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.')
          : _json(detalleFalso(oferta.first));
    }
    if (ruta == '/comercios/me' && r.method == 'GET') {
      return horario == null
          ? _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.')
          : _json(horario);
    }
    if (ruta.startsWith('/comercios/me/publicaciones')) {
      return _publicaciones(r, ruta, cuerpo);
    }

    const base = '/comercios/me/plantillas';
    if (ruta == base && r.method == 'GET') {
      final todas = r.url.queryParameters['incluirArchivadas'] == 'true';
      return _json([
        for (final p in plantillas.values)
          if (todas || p['archivada'] != true) p,
      ]);
    }
    if (ruta == base && r.method == 'POST') {
      final id = 'p${siguiente++}';
      plantillas[id] = {
        ...cuerpo as Map<String, dynamic>,
        'plantillaId': id,
        'archivada': false,
        'creadaEn': ahora,
        'actualizadaEn': ahora,
      };
      return _json(plantillas[id], 201);
    }
    final m = RegExp(r'^/comercios/me/plantillas/([^/]+)(/archivar)?$')
        .firstMatch(ruta);
    if (m != null) {
      final p = plantillas[m[1]];
      if (p == null) return _error(404, 'NO_ENCONTRADO', 'No existe.');
      if (m[2] != null) {
        p['archivada'] = true;
        return _json(p);
      }
      if (r.method == 'PUT') {
        if (p['archivada'] == true) {
          return _error(
            409,
            'TRANSICION_NO_PERMITIDA',
            'La plantilla está archivada.',
          );
        }
        p.addAll(cuerpo as Map<String, dynamic>);
        return _json(p);
      }
      return _json(p);
    }
    if (ruta.startsWith('/auth/')) return _cuentas(ruta, cuerpo);
    return _error(404, 'NO_ENCONTRADO', 'Ruta desconocida.');
  });

  /// Cuentas (RF-01, RF-02 y RF-04): correos y RUT ya registrados y códigos
  /// de enlace con su estado (VIGENTE, USADO o VENCIDO).
  final correos = <String>{'usado@correo.cl'};
  final ruts = <String>{'76543210-3'};
  final enlaces = <String, String>{};
  static const generico =
      'Si el correo está registrado, recibirás un enlace en los próximos '
      'minutos';

  http.Response _errorCampo(int estado, String codigo, String campo) => _json({
    'code': codigo,
    'message': 'Mensaje del servidor',
    'details': [
      {'campo': campo, 'motivo': 'motivo', 'valor': '***'},
    ],
  }, estado);

  http.Response _enlace(String? token, http.Response Function() bien) {
    final estado = enlaces[token];
    if (estado == null) {
      return _error(404, 'RECURSO_NO_ENCONTRADO', 'No se encontró el enlace.');
    }
    if (estado == 'USADO') {
      return _error(409, 'ENLACE_YA_USADO', 'Este enlace ya fue utilizado');
    }
    if (estado == 'VENCIDO') {
      return _error(422, 'ENLACE_EXPIRADO', 'El enlace ha expirado');
    }
    enlaces[token!] = 'USADO';
    return bien();
  }

  http.Response _cuentas(String ruta, dynamic cuerpo) {
    final datos = (cuerpo ?? {}) as Map<String, dynamic>;
    switch (ruta) {
      case '/auth/registro/vecino':
        if (correos.contains(datos['email'])) {
          return _errorCampo(409, 'EMAIL_YA_REGISTRADO', 'email');
        }
        correos.add(datos['email'] as String);
        return _json({
          'usuarioId': 'v9',
          'email': datos['email'],
          'rol': 'VECINO',
          'estado': 'PENDIENTE_VERIFICACION',
          'creadoEn': '2026-12-04T17:05:00-03:00',
        }, 201);
      case '/auth/registro/comercio':
        if (ruts.contains(datos['rutComercial'])) {
          return _errorCampo(409, 'RUT_YA_REGISTRADO', 'rutComercial');
        }
        final local = datos['local'] as Map;
        if ((local['direccion'] as String).contains('Inexistente')) {
          return _errorCampo(422, 'DIRECCION_NO_ENCONTRADA', 'local.direccion');
        }
        ruts.add(datos['rutComercial'] as String);
        return _json({
          'usuarioId': 'c9',
          'comercioId': 'k9',
          'rol': 'COMERCIANTE',
          'estado': 'PENDIENTE_VERIFICACION',
          'nombreComercial': local['nombreComercial'],
          'comuna': local['comuna'],
          'ubicacion': {'lat': -38.73, 'lng': -72.6},
          'creadoEn': '2026-12-04T17:05:00-03:00',
        }, 201);
      case '/auth/verificacion-email/confirmar':
        return _enlace(
          datos['token'] as String?,
          () => _json({
            'usuarioId': 'v9',
            'email': 'nuevo@correo.cl',
            'rol': 'VECINO',
            'estado': 'ACTIVA',
            'creadoEn': '2026-12-04T17:05:00-03:00',
          }),
        );
      case '/auth/verificacion-email/reenviar':
      case '/auth/password/recuperacion':
        return _json({'mensaje': generico}, 202);
      case '/auth/password/restablecer':
        final clave = datos['nuevaPassword'] as String;
        if (clave.length < 8) {
          return _errorCampo(422, 'PASSWORD_NO_CUMPLE', 'password');
        }
        return _enlace(datos['token'] as String?, () => http.Response('', 204));
    }
    return _error(404, 'NO_ENCONTRADO', 'Ruta desconocida.');
  }

  /// Perfil del local (#10). Null: la ruta no responde, como en develop.
  Map<String, dynamic>? horario;

  /// Publicaciones propias (#19–23) por id; "ajena" es de otro comercio.
  final publicadas = <String, Map<String, dynamic>>{};
  final _porClave = <String, String>{};

  // Reglas de RF-08 a RF-11 que usa la web. La hora del servidor es 12:00
  // del 4 de diciembre y el local cierra a las 21:00.
  http.Response _publicaciones(http.Request r, String ruta, dynamic cuerpo) {
    const base = '/comercios/me/publicaciones';
    if (r.method == 'POST' &&
        (ruta == base || ruta == '$base/previsualizacion')) {
      final d = cuerpo as Map<String, dynamic>;
      final p = plantillas[d['plantillaId']];
      if (p == null) return _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.');
      if (p['archivada'] == true) {
        return _error(409, 'TRANSICION_NO_PERMITIDA', 'Está archivada.');
      }
      final valor = d['valorMinimoGarantizado'] as int;
      final precio = d['precioRemate'] as int;
      if (precio * 2 > valor) {
        return _error(422, 'DESCUENTO_INSUFICIENTE', 'Descuento bajo.');
      }
      final fin = d['ventanaFin'] as String;
      if (fin.compareTo('2026-12-04T12:00') <= 0) {
        return _error(422, 'VENTANA_INVALIDA', 'Horario inválido.');
      }
      if (fin.substring(11, 16).compareTo('21:00') >= 0) {
        return _error(
          422,
          'VENTANA_POSTERIOR_AL_CIERRE',
          'Posterior a la hora de cierre.',
        );
      }
      final cantidad = d['cantidad'] as int;
      final ventana = {
        'inicio': d['ventanaInicio'],
        'fin': fin,
        'limiteRetiro': '2026-12-04T20:30:00-03:00',
        'corteCierre': '2026-12-04T21:00:00-03:00',
      };
      final resumen = {
        'plantillaId': d['plantillaId'],
        'nombre': p['nombre'],
        'categoria': p['categoria'],
      };
      if (ruta != base) {
        return _json({
          'borrador': d,
          'plantilla': resumen,
          'descuentoPorcentaje': ((valor - precio) * 100 / valor).round(),
          'ahorroMinimo': valor - precio,
          'ventana': ventana,
          'totalPotencial': cantidad * precio,
          'comisionPorcentaje': 0,
        });
      }
      if (d['declaracionSanitaria'] != true) {
        return _error(422, 'DECLARACION_SANITARIA_REQUERIDA', 'Falta.');
      }
      final clave = r.headers['X-Idempotency-Key'];
      final repetida = _porClave[clave];
      if (repetida != null) return _json(publicadas[repetida], 201);
      final id = 'n${siguiente++}';
      if (clave != null) _porClave[clave] = id;
      publicadas[id] = {
        'publicacionId': id,
        'plantilla': resumen,
        'precioRemate': precio,
        'valorMinimoGarantizado': valor,
        'descuentoPorcentaje': ((valor - precio) * 100 / valor).round(),
        'ventana': ventana,
        'conteo': {
          'total': cantidad,
          'disponible': cantidad,
          'reservada': 0,
          'retirada': 0,
          'expirada': 0,
          'despublicada': 0,
        },
        'ventaAbierta': true,
        'totalPotencial': cantidad * precio,
        'pedidosConfirmados': <Object>[],
        'creadaEn': '2026-12-04T12:00:00-03:00',
        'fecha': '2026-12-04',
      };
      return _json(publicadas[id], 201);
    }
    if (ruta == base) {
      final q = r.url.queryParameters;
      final fecha = q['fecha'];
      final lista = [
        for (final p in publicadas.values.toList().reversed)
          if (p['fecha'] == fecha && p['publicacionId'] != 'ajena') p,
      ];
      final page = int.parse(q['page'] ?? '0');
      final size = int.parse(q['size'] ?? '20');
      return _json({
        'items': lista.skip(page * size).take(size).toList(),
        'meta': {
          'page': page,
          'size': size,
          'totalItems': lista.length,
          'totalPages': (lista.length + size - 1) ~/ size,
        },
      });
    }
    final m = RegExp('^$base/([^/]+)(/despublicar)?\$').firstMatch(ruta);
    if (m == null) return _error(404, 'NO_ENCONTRADO', 'Ruta desconocida.');
    final id = m[1]!;
    if (id == 'invalido') {
      return _error(400, 'VALIDACION_ESQUEMA', 'Id inválido.');
    }
    if (id == 'ajena') {
      return _error(403, 'RECURSO_AJENO', 'Es de otro comercio.');
    }
    final p = publicadas[id];
    if (p == null) return _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.');
    if (m[2] == null) return _json(p);
    final conteo = p['conteo'] as Map<String, dynamic>;
    final disponibles = conteo['disponible'] as int;
    if (disponibles == 0) {
      return _error(
        409,
        'TRANSICION_NO_PERMITIDA',
        'No hay bolsas disponibles para despublicar',
      );
    }
    final pedida = (cuerpo as Map)['cantidad'] as int;
    final n = pedida < disponibles ? pedida : disponibles;
    conteo['disponible'] = disponibles - n;
    conteo['despublicada'] = (conteo['despublicada'] as int) + n;
    return _json({
      'publicacionId': id,
      'cantidadSolicitada': pedida,
      'cantidadDespublicada': n,
      'conteo': conteo,
    });
  }

  /// Pedidos en el carrito (RESERVADA), uno por comercio.
  final carrito = <Map<String, dynamic>>[];

  /// Respuestas ya dadas por clave de idempotencia.
  final claves = <String, http.Response>{};

  /// Credenciales por pedido.
  final credenciales = <String, Map<String, dynamic>>{};
  bool pasarelaCaida = false;
  int maxRetenidas = 3;

  int get retenidas =>
      carrito.fold(0, (n, p) => n + (p['items'] as List).length);

  Map<String, dynamic> _carrito() {
    final ahora = clock.now();
    carrito.removeWhere(
      (p) => !DateTime.parse(p['retencionExpiraEn']).isAfter(ahora),
    );
    return {
      'pedidos': carrito,
      'bolsasRetenidas': retenidas,
      'maxBolsasRetenidas': maxRetenidas,
      'total': carrito.fold(0, (n, p) => n + (p['total'] as int)),
      'horaServidor': ahora.toUtc().toIso8601String(),
    };
  }

  // Reglas de RF-20 a RF-22 que usa la web.
  http.Response? _compra(http.Request r, String ruta, Object? cuerpo) {
    final clave = r.headers['X-Idempotency-Key'];
    if (ruta == '/vecinos/me/carrito' && r.method == 'GET') {
      return _json(_carrito());
    }
    if (ruta == '/vecinos/me/carrito' && r.method == 'DELETE') {
      carrito.clear();
      return http.Response('', 204);
    }
    if (ruta == '/vecinos/me/carrito/items' && r.method == 'POST') {
      if (clave == null) return _error(400, 'VALIDACION_ESQUEMA', 'Sin clave.');
      if (claves[clave] != null) return claves[clave]!;
      final id = (cuerpo as Map)['publicacionId'];
      final oferta = cercanas.where((b) => b['publicacionId'] == id);
      final http.Response respuesta;
      if (oferta.isEmpty || oferta.first['bolsasDisponibles'] == 0) {
        respuesta = _error(
          409,
          'STOCK_AGOTADO',
          'Esta bolsa ya no está disponible',
        );
      } else if (retenidas >= maxRetenidas) {
        respuesta = _error(
          422,
          'LIMITE_RETENCIONES_ALCANZADO',
          'Ya tienes 3 bolsas retenidas; paga o libera una para continuar',
        );
      } else {
        final b = oferta.first;
        b['bolsasDisponibles'] = (b['bolsasDisponibles'] as int) - 1;
        final comercio = b['comercio']['nombreComercial'];
        var pedido = carrito
            .where((p) => p['comercio']['nombreComercial'] == comercio)
            .firstOrNull;
        if (pedido == null) {
          pedido = pedidoFalso(
            'k${siguiente++}',
            'RESERVADA',
            comercio: comercio,
            precios: const [],
            retencionExpiraEn: clock.now().add(const Duration(minutes: 10)),
          );
          carrito.add(pedido);
        }
        pedido['items'] = <dynamic>[
          ...pedido['items'] as List,
          {
            'itemId': 'i${siguiente++}',
            'bolsaId': 'b${siguiente++}',
            'publicacionId': id,
            'categoria': b['categoria'],
            'nombre': b['nombre'],
            'precioRemate': b['precioRemate'],
            'valorMinimoGarantizado': b['valorMinimoGarantizado'],
            'estadoBolsa': 'RESERVADA',
          },
        ];
        pedido['total'] = (pedido['total'] as int) + (b['precioRemate'] as int);
        respuesta = _json(_carrito(), 201);
      }
      return claves[clave] = respuesta;
    }
    final item = RegExp(r'^/vecinos/me/carrito/items/([^/]+)$')
        .firstMatch(ruta);
    if (item != null && r.method == 'DELETE') {
      for (final p in carrito) {
        final items = p['items'] as List;
        final i = items.indexWhere((x) => x['itemId'] == item[1]);
        if (i < 0) continue;
        p['total'] = (p['total'] as int) - (items[i]['precioRemate'] as int);
        items.removeAt(i);
        if (items.isEmpty) carrito.remove(p);
        return _json(_carrito());
      }
      return _error(404, 'RECURSO_NO_ENCONTRADO', 'No se encontró el item.');
    }
    final pago = RegExp(r'^/vecinos/me/pedidos/([^/]+)/pago$').firstMatch(ruta);
    if (pago != null && r.method == 'POST') {
      if (clave == null) return _error(400, 'VALIDACION_ESQUEMA', 'Sin clave.');
      if (claves[clave] != null) return claves[clave]!;
      final c = cuerpo as Map;
      final p = carrito.where((x) => x['pedidoId'] == pago[1]).firstOrNull;
      if (pasarelaCaida) {
        return _error(
          503,
          'PASARELA_NO_DISPONIBLE',
          'La pasarela no está disponible. Reintenta con la misma clave.',
        );
      }
      final http.Response respuesta;
      if (p == null) {
        respuesta = _error(
          409,
          'RETENCION_VENCIDA',
          'Tu retención venció y las bolsas volvieron a la venta',
        );
      } else if ((c['aceptaciones'] as Map).values.any((v) => v != true) ||
          (c['aceptaciones'] as Map).length != 7) {
        respuesta = _error(
          422,
          'CONDICIONES_NO_ACEPTADAS',
          'Debes aceptar las condiciones de compra para continuar',
        );
      } else {
        respuesta = _json({
          'sesionPagoId': 'ps_${pago[1]}',
          'pedidoId': pago[1],
          'numeroPedido': p['numeroPedido'],
          'monto': p['total'],
          'moneda': 'CLP',
          'urlPago': 'https://pasarela.example/checkout/ps_${pago[1]}',
          'expiraEn': p['retencionExpiraEn'],
          'estado': 'CREADA',
        }, 201);
      }
      return claves[clave] = respuesta;
    }
    final credencial = RegExp(r'^/vecinos/me/pedidos/([^/]+)/credencial$')
        .firstMatch(ruta);
    if (credencial != null) {
      final id = credencial[1]!;
      if (id == 'ajeno') {
        return _error(403, 'RECURSO_AJENO', 'El pedido es de otro vecino.');
      }
      final p = rescates.where((x) => x['pedidoId'] == id).firstOrNull;
      if (p == null) {
        return _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.');
      }
      if (p['estado'] == 'RETIRADA' || p['estado'] == 'EXPIRADA_NO_SHOW') {
        return _error(409, 'PEDIDO_RESUELTO', 'Este pedido ya fue resuelto.');
      }
      if (p['estado'] != 'CONFIRMADA') {
        return _error(409, 'TRANSICION_NO_PERMITIDA', 'Sin pago confirmado.');
      }
      return _json(credenciales[id] ?? credencialFalsa(p));
    }
    final uno = RegExp(r'^/vecinos/me/pedidos/([^/]+)$').firstMatch(ruta);
    if (uno != null) {
      final id = uno[1]!;
      if (id == 'ajeno') {
        return _error(403, 'RECURSO_AJENO', 'El pedido es de otro vecino.');
      }
      final p = [
        ...carrito,
        ...rescates,
      ].where((x) => x['pedidoId'] == id).firstOrNull;
      return p == null
          ? _error(404, 'RECURSO_NO_ENCONTRADO', 'No existe.')
          : _json(p);
    }
    return null;
  }

  int contar(String metodo, String ruta) => pedidos
      .where(
        (r) =>
            r.method == metodo &&
            r.url.path.replaceFirst('/api/v1', '') == ruta,
      )
      .length;

  // Reglas de #25 que usa la web: origen, zona, búsqueda, categorías y
  // páginas desde 0.
  http.Response _cercanas(http.Request r) {
    final p = r.url.queryParametersAll;
    String? uno(String clave) => p[clave]?.single;
    final lat = double.tryParse(uno('lat') ?? '');
    final String origen;
    if (lat != null) {
      if (lat > -38.5 || lat < -39) {
        return _error(
          422,
          'FUERA_DE_ZONA_PILOTO',
          'Salva Bolsa opera solo en Temuco y Padre Las Casas',
        );
      }
      origen = 'GPS_DISPOSITIVO';
    } else if (r.headers['authorization'] != null) {
      origen = 'COMUNA_PERFIL';
    } else if (uno('comuna') != null) {
      origen = 'COMUNA_PARAMETRO';
    } else {
      return _error(
        422,
        'UBICACION_REQUERIDA',
        'Elige una comuna de la zona piloto para ver bolsas cercanas',
      );
    }
    final q = (uno('q') ?? '').toLowerCase();
    final elegidas = p['categorias'] ?? const [];
    final todas = [
      for (final b in cercanas)
        if ((elegidas.isEmpty || elegidas.contains(b['categoria'])) &&
            (b['comercio']['nombreComercial'] as String).toLowerCase().contains(
              q,
            ))
          b,
    ];
    final pagina = int.parse(uno('page') ?? '0');
    final tamano = int.parse(uno('size') ?? '20');
    return _json({
      'items': todas.skip(pagina * tamano).take(tamano).toList(),
      'meta': {
        'page': pagina,
        'size': tamano,
        'totalItems': todas.length,
        'totalPages': (todas.length + tamano - 1) ~/ tamano,
      },
      'origenUbicacion': origen,
      'horaServidor': horaServidor,
    });
  }
}

/// Pedido de Mis rescates con los datos del contrato.
Map<String, dynamic> pedidoFalso(
  String id,
  String estado, {
  String comercio = 'Panadería Los Aromos',
  List<int> precios = const [2990],
  DateTime? retencionExpiraEn,
  List<Map<String, dynamic>> reembolsos = const [],
}) => {
  'pedidoId': id,
  'numeroPedido': 'P-20260924-$id',
  'estado': estado,
  'insignia': const {
    'RESERVADA': 'En carrito',
    'CONFIRMADA': 'Pagado · Pendiente de retiro',
    'RETIRADA': 'Retirado',
    'EXPIRADA_NO_SHOW': 'No retirado',
    'ANULADA': 'Anulado',
    'CANCELADA_REEMBOLSADA': 'Cancelado · Reembolsado',
  }[estado],
  'comercio': {
    'comercioId': 'c1',
    'nombreComercial': comercio,
    'direccion': 'Av. Alemania 0845',
    'comuna': 'TEMUCO',
  },
  'items': [
    for (final (i, precio) in precios.indexed)
      {
        'itemId': '$id-$i',
        'bolsaId': 'b$i',
        'publicacionId': 'o$i',
        'categoria': 'PANADERIA_PASTELERIA',
        'nombre': 'Bolsa de pan $i',
        'precioRemate': precio,
        'valorMinimoGarantizado': 9500,
        'estadoBolsa': 'RESERVADA',
      },
  ],
  'total': precios.fold(0, (a, b) => a + b),
  'ventana': {
    'inicio': '2026-09-24T19:00:00-03:00',
    'fin': '2026-09-24T20:15:00-03:00',
    'limiteRetiro': '2026-09-24T20:30:00-03:00',
    'corteCierre': '2026-09-24T21:00:00-03:00',
  },
  'retencionExpiraEn': ?retencionExpiraEn?.toUtc().toIso8601String(),
  'credencialDisponible': estado == 'CONFIRMADA',
  'reembolsos': reembolsos,
  'creadoEn': '2026-09-24T18:02:00-03:00',
  'actualizadoEn': '2026-09-24T18:02:00-03:00',
};

/// Credencial de retiro de un pedido pagado, con los datos del contrato.
Map<String, dynamic> credencialFalsa(
  Map<String, dynamic> pedido, {
  String codigo = '482913',
  DateTime? expiraEn,
  bool venceAntes = false,
}) => {
  'credencialId': 'cr-${pedido['pedidoId']}',
  'pedidoId': pedido['pedidoId'],
  'numeroPedido': pedido['numeroPedido'],
  'qrToken': 'eyJhbGciOiJFUzI1NiJ9.eyJwaWQiOiIke3BlZGlkb319.firma-$codigo',
  'codigoRespaldo': codigo,
  'emitidaEn': '2026-09-24T18:10:00-03:00',
  'expiraEn': (expiraEn ?? clock.now().add(const Duration(hours: 3)))
      .toUtc()
      .toIso8601String(),
  'vigenciaSegundos': 10800,
  'comercio': pedido['comercio'],
  'ventana': pedido['ventana'],
  'items': pedido['items'],
  'venceAntesDelLimiteRetiro': venceAntes,
  'almacenamientoOffline': true,
};

/// Detalle de una publicación (#26) a partir de su tarjeta de Descubrir.
Map<String, dynamic> detalleFalso(
  Map<String, dynamic> cercana, {
  List<String> alergenos = const ['GLUTEN', 'HUEVO'],
  bool? agregable,
  bool conDistancia = true,
}) => {
  ...cercana,
  if (!conDistancia) 'distanciaMetros': null,
  'descripcionContenido': 'Puede incluir marraquetas, hallullas y berlines',
  'alergenos': alergenos,
  'ahorroMinimo':
      (cercana['valorMinimoGarantizado'] as int) -
      (cercana['precioRemate'] as int),
  'agregable': agregable ?? (cercana['bolsasDisponibles'] as int) > 0,
  'avisos': {
    'contenidoSorpresa':
        'El contenido exacto es sorpresa; se garantiza el valor mínimo '
        'informado.',
    'reglaNoRetiro':
        'Si no retiras antes de las 20:30, al cierre del local (21:00) se '
        'reembolsa el 30 % y el producto se descarta.',
    'sinCancelacion': 'Una vez pagada, la compra no puede cancelarse.',
  },
}..removeWhere((k, v) => k == 'distanciaMetros' && v == null);
