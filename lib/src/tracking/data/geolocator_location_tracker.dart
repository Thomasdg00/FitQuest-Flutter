import 'package:geolocator/geolocator.dart';

import '../../domain/workout/route_point.dart';

/// Esito del controllo di disponibilità del GPS e dei relativi permessi di localizzazione.
enum LocationTrackingAvailability {
  available,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

// ponytail: concrete tracker without single-impl LocationTracker interface.
/// Wrapper su `Geolocator` per verificare permessi GPS ed esporre lo stream di `RoutePoint`.
class GeolocatorLocationTracker {
  const GeolocatorLocationTracker();

  /// Verifica se il servizio GPS è attivo e controlla lo stato attuale del permesso di posizione.
  Future<LocationTrackingAvailability> checkAvailability() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationTrackingAvailability.serviceDisabled;
    }

    return _mapPermission(await Geolocator.checkPermission());
  }

  /// Richiede il permesso di posizione in foreground se attualmente negato (e GPS attivo).
  Future<LocationTrackingAvailability> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationTrackingAvailability.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return _mapPermission(permission);
  }

  /// Espone lo stream continuo di posizioni GPS (accuratezza massima, filtro 5 metri) convertite in `RoutePoint` UTC.
  Stream<RoutePoint> get positionStream {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 5,
      ),
    ).map(
      (position) => RoutePoint(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: position.timestamp.toUtc(),
      ),
    );
  }

  /// Traduce `LocationPermission` di Geolocator nel corrispondente valore di `LocationTrackingAvailability`.
  static LocationTrackingAvailability _mapPermission(
    LocationPermission permission,
  ) {
    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse => LocationTrackingAvailability.available,
      LocationPermission.denied ||
      LocationPermission.unableToDetermine =>
        LocationTrackingAvailability.permissionDenied,
      LocationPermission.deniedForever =>
        LocationTrackingAvailability.permissionDeniedForever,
    };
  }
}
