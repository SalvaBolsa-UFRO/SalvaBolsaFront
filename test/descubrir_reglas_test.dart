import 'package:flutter_test/flutter_test.dart';
import 'package:salvabolsa/models/bolsa_cercana.dart';
import 'package:salvabolsa/screens/vecino/descubrir/filtros.dart';
import 'package:salvabolsa/services/descubrir.dart';
import 'package:salvabolsa/services/formato.dart';

FiltrosDescubrir leer(String consulta) => FiltrosDescubrir.leer(
  Uri.parse('/vecino/descubrir$consulta').queryParametersAll,
);

const sinFiltros = FiltrosDescubrir();

BolsaCercana bolsa(String fin) => BolsaCercana(
  publicacionId: 'p',
  nombre: 'Bolsa',
  categoria: 'LACTEOS',
  nombreComercial: 'Local',
  direccion: 'Calle 1',
  comuna: 'TEMUCO',
  distanciaMetros: 10,
  ventana: Ventana(
    DateTime.parse(fin),
    DateTime.parse(fin),
    DateTime.parse(fin),
  ),
  bolsasDisponibles: 1,
  precioRemate: 1000,
  valorMinimoGarantizado: 2000,
  descuentoPorcentaje: 50,
);

PaginaCercanas pagina(String? hora, List<String> fines) => PaginaCercanas(
  items: [for (final f in fines) bolsa(f)],
  totalItems: fines.length,
  totalPaginas: 1,
  origen: 'COMUNA_PARAMETRO',
  horaServidor: hora == null ? null : DateTime.parse(hora),
);

void main() {
  group('filtros en la dirección', () {
    final casos = {
      '': sinFiltros,
      '?q=%20aromos%20': const FiltrosDescubrir(texto: 'aromos'),
      '?categorias=LACTEOS': const FiltrosDescubrir(categorias: ['LACTEOS']),
      '?categorias=LACTEOS&categorias=FIAMBRERIA&categorias=OTRA':
          const FiltrosDescubrir(categorias: ['LACTEOS', 'FIAMBRERIA']),
      '?comuna=TEMUCO&pagina=3': const FiltrosDescubrir(
        comuna: 'TEMUCO',
        pagina: 3,
      ),
      '?comuna=SANTIAGO&pagina=0&categorias=toString': sinFiltros,
      '?comuna=toString&pagina=-1&q': sinFiltros,
      '?q=uno&q=dos&pagina=1234567': sinFiltros,
    };
    for (final MapEntry(:key, :value) in casos.entries) {
      test('la dirección "$key" se lee bien', () => expect(leer(key), value));
    }

    test('las categorías siguen el orden de la lista', () {
      expect(
        leer('?categorias=LACTEOS&categorias=PANADERIA_PASTELERIA').categorias,
        ['PANADERIA_PASTELERIA', 'LACTEOS'],
      );
    });

    test('la búsqueda se corta en 60 letras, como pide el backend', () {
      expect(leer('?q=${'a' * 80}').texto, hasLength(60));
      // Un emoji cuenta como una letra, igual que en el backend.
      expect(leer('?q=${'😀' * 70}').texto.runes, hasLength(60));
    });

    test('los filtros escritos se vuelven a leer iguales', () {
      const filtros = FiltrosDescubrir(
        texto: 'pan & té',
        categorias: ['FRUTAS_VERDURAS', 'LACTEOS'],
        comuna: 'PADRE_LAS_CASAS',
        pagina: 2,
      );
      final uri = Uri(
        path: '/vecino/descubrir',
        queryParameters: filtros.escribir(),
      );
      expect(
        FiltrosDescubrir.leer(Uri.parse('$uri').queryParametersAll),
        filtros,
      );
      expect(sinFiltros.escribir(), isEmpty);
    });

    test('cambiar un filtro vuelve a la primera página', () {
      const filtros = FiltrosDescubrir(
        texto: 'pan',
        comuna: 'TEMUCO',
        pagina: 4,
      );
      expect(
        filtros.cambiar(texto: 'queso'),
        const FiltrosDescubrir(texto: 'queso', comuna: 'TEMUCO'),
      );
      expect(
        filtros.cambiar(comuna: () => null),
        const FiltrosDescubrir(texto: 'pan'),
      );
      expect(filtros.cambiar(pagina: 2).pagina, 2);
      expect(filtros.hayFiltros, isTrue);
      expect(const FiltrosDescubrir(comuna: 'TEMUCO').hayFiltros, isFalse);
    });
  });

  group('consulta al backend', () {
    const base = '/publicaciones/cercanas?page=';
    final casos = {
      'sin posición ni comuna': (const Busqueda(), '${base}0&size=12'),
      'con comuna': (
        const Busqueda(comuna: 'TEMUCO', pagina: 2),
        '${base}1&size=12&comuna=TEMUCO',
      ),
      'con posición, que vale más que la comuna': (
        const Busqueda(posicion: Posicion(-38.7, -72.5), comuna: 'TEMUCO'),
        '${base}0&size=12&lat=-38.7&lng=-72.5',
      ),
      'con texto y varias categorías': (
        const Busqueda(
          texto: 'pan & té',
          categorias: ['LACTEOS', 'FIAMBRERIA'],
        ),
        '${base}0&size=12&q=pan+%26+t%C3%A9'
            '&categorias=LACTEOS&categorias=FIAMBRERIA',
      ),
    };
    for (final MapEntry(:key, :value) in casos.entries) {
      test(
        'pide las bolsas cercanas $key',
        () => expect(value.$1.ruta, value.$2),
      );
    }
  });

  test('dice cuántas bolsas y ofertas quedan', () {
    expect(quedan(1), 'Queda 1 bolsa');
    expect(quedan(4), 'Quedan 4 bolsas');
    expect(cuantasOfertas(1), '1 oferta');
    expect(cuantasOfertas(0), '0 ofertas');
  });

  test(
    'calcula cuánto falta para el próximo cierre con la hora del servidor',
    () {
      const hora = '2026-10-09T20:00:00-03:00';
      expect(
        proximoCierre(
          pagina(hora, [
            '2026-10-09T21:00:00-03:00',
            '2026-10-09T20:15:00-03:00',
          ]),
        ),
        const Duration(minutes: 15),
      );
      expect(
        proximoCierre(pagina(hora, ['2026-10-09T19:00:00-03:00'])),
        const Duration(seconds: 5),
      );
      expect(proximoCierre(pagina(hora, [])), isNull);
      expect(proximoCierre(pagina(null, [hora])), isNull);
    },
  );

  group('formato', () {
    test('distancias en metros o kilómetros con coma', () {
      final casos = {
        0: '0 m',
        350: '350 m',
        999: '999 m',
        1000: '1,0 km',
        1249: '1,2 km',
        1250: '1,3 km',
        12345: '12,3 km',
      };
      casos.forEach((metros, texto) => expect(distancia(metros), texto));
    });

    test('hora de Chile de 24 horas y ventana con guion largo', () {
      // Diciembre: UTC−3. Julio: UTC−4.
      expect(hora(DateTime.utc(2026, 12, 4, 22, 0)), '19:00');
      expect(hora(DateTime.utc(2026, 7, 4, 4, 5)), '00:05');
      expect(
        ventanaHoraria(
          DateTime.parse('2026-10-09T19:00:00-03:00'),
          DateTime.parse('2026-10-09T20:15:00-03:00'),
        ),
        '19:00–20:15',
      );
    });
  });

  test('lee una página del contrato', () {
    final datos = PaginaCercanas.fromJson({
      'items': [
        {
          'publicacionId': 'p1',
          'nombre': 'Bolsa de pan',
          'categoria': 'PANADERIA_PASTELERIA',
          'comercio': {
            'comercioId': 'c1',
            'nombreComercial': 'Panadería Los Aromos',
            'direccion': 'Av. Alemania 0410',
            'comuna': 'TEMUCO',
            'ubicacion': {'lat': -38.7, 'lng': -72.6},
          },
          'distanciaMetros': 350,
          'bolsasDisponibles': 3,
          'precioRemate': 3990,
          'valorMinimoGarantizado': 9500,
          'descuentoPorcentaje': 58,
          'ventana': {
            'inicio': '2026-10-09T19:00:00.123456-03:00',
            'fin': '2026-10-09T20:15:00-03:00',
            'limiteRetiro': '2026-10-09T20:30:00-03:00',
            'corteCierre': '2026-10-09T21:00:00-03:00',
          },
        },
      ],
      'meta': {'page': 0, 'size': 12, 'totalItems': 1, 'totalPages': 1},
      'origenUbicacion': 'COMUNA_PERFIL',
      'horaServidor': '2026-10-09T18:50:00-03:00',
    });
    final b = datos.items.single;
    expect(b.nombreComercial, 'Panadería Los Aromos');
    expect(ventanaHoraria(b.ventana.inicio, b.ventana.fin), '19:00–20:15');
    expect(hora(b.ventana.limiteRetiro), '20:30');
    expect(datos.origen, 'COMUNA_PERFIL');
    expect(proximoCierre(datos), const Duration(minutes: 85));
  });
}
