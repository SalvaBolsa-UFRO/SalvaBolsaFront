import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:salvabolsa/plataforma/ubicacion_gps.dart';

class _GpsDePrueba extends GeolocatorPlatform {
  bool activo = true;
  LocationPermission permiso = LocationPermission.denied;
  LocationPermission respuesta = LocationPermission.denied;
  bool demora = false;
  int solicitudes = 0;
  LocationSettings? ajustes;

  @override
  Future<bool> isLocationServiceEnabled() async => activo;

  @override
  Future<LocationPermission> checkPermission() async => permiso;

  @override
  Future<LocationPermission> requestPermission() async {
    solicitudes++;
    return respuesta;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    ajustes = locationSettings;
    if (demora) throw TimeoutException('GPS sin posición');
    return Position(
      latitude: -38.7359,
      longitude: -72.5904,
      timestamp: DateTime.utc(2026, 12, 7),
      accuracy: 1,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 1,
    );
  }
}

void main() {
  late _GpsDePrueba gps;
  setUp(() {
    final original = GeolocatorPlatform.instance;
    gps = _GpsDePrueba();
    GeolocatorPlatform.instance = gps;
    addTearDown(() => GeolocatorPlatform.instance = original);
  });

  test('pide permiso y devuelve null si se deniega', () async {
    expect(await posicionGps(), isNull);
    expect(gps.solicitudes, 1);
    expect(gps.ajustes, isNull);
    gps.permiso = LocationPermission.deniedForever;
    expect(await posicionGps(), isNull);
    expect(gps.solicitudes, 1);
  });

  test('con el GPS apagado usa la comuna sin pedir permiso', () async {
    gps.activo = false;
    expect(await posicionGps(), isNull);
    expect(gps.solicitudes, 0);
  });

  test('devuelve la posición con el permiso recién concedido', () async {
    gps.respuesta = LocationPermission.whileInUse;
    final posicion = await posicionGps();
    expect(posicion?.lat, -38.7359);
    expect(posicion?.lng, -72.5904);
    expect(gps.ajustes?.timeLimit, const Duration(seconds: 10));
  });

  test('si el GPS tarda demasiado puede buscar por comuna', () async {
    gps.permiso = LocationPermission.whileInUse;
    gps.demora = true;
    expect(await posicionGps(), isNull);
    expect(gps.solicitudes, 0);
  });

  test('permisoGps consulta sin pedir permiso', () async {
    expect(await permisoGps(), isFalse);
    gps.permiso = LocationPermission.whileInUse;
    expect(await permisoGps(), isTrue);
    expect(gps.solicitudes, 0);
  });
}
