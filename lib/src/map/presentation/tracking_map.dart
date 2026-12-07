import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/workout/route_point.dart';

const activeRoutePolylineId = 'active-route';
const fallbackCameraTarget = LatLng(43.6158, 13.5189);
const fallbackCameraZoom = 13.0;
const activeRouteCameraZoom = 16.0;
const savedRouteCameraZoom = 15.0;
const activeRouteColor = Color(0xFF2E7D32);

// ponytail: kept single bool provider so widget tests skip native GoogleMap platform views.
/// Flag per abilitare/disabilitare la mappa nativa Google Maps (disattivato nei widget test).
final trackingMapEnabledProvider = Provider<bool>((ref) => true);

/// Dati pronti per il rendering della mappa: punti `LatLng`, polilinea, camera iniziale e ultima posizione.
class RouteMapData {
  const RouteMapData({
    required this.path,
    required this.polylines,
    required this.initialCameraPosition,
    required this.latestPosition,
  });

  final List<LatLng> path;
  final Set<Polyline> polylines;
  final CameraPosition initialCameraPosition;
  final LatLng? latestPosition;
}

/// Trasforma una sequenza di `RoutePoint` in `RouteMapData` per la mappa live o salvata.
/// Se `centerOnBounds` è `true` centra la camera sul punto medio del percorso; altrimenti segue l'ultimo punto.
RouteMapData buildRouteMapData(
  Iterable<RoutePoint> routePoints, {
  required bool centerOnBounds,
}) {
  final path = List<LatLng>.unmodifiable(
    routePoints.map((point) => LatLng(point.latitude, point.longitude)),
  );
  final latestPosition = path.isEmpty ? null : path.last;
  final cameraTarget = centerOnBounds ? _routeCenter(path) : latestPosition;
  final routeZoom = centerOnBounds
      ? savedRouteCameraZoom
      : activeRouteCameraZoom;

  return RouteMapData(
    path: path,
    polylines: path.isEmpty
        ? const <Polyline>{}
        : {
            Polyline(
              polylineId: const PolylineId(activeRoutePolylineId),
              points: path,
              color: activeRouteColor,
              width: 5,
            ),
          },
    initialCameraPosition: CameraPosition(
      target: cameraTarget ?? fallbackCameraTarget,
      zoom: cameraTarget == null ? fallbackCameraZoom : routeZoom,
    ),
    latestPosition: latestPosition,
  );
}

/// Calcola il centro geografico della bounding box di `path` usando min/max di latitudine e longitudine.
LatLng? _routeCenter(List<LatLng> path) {
  if (path.isEmpty) {
    return null;
  }

  var minLat = path.first.latitude;
  var maxLat = path.first.latitude;
  var minLng = path.first.longitude;
  var maxLng = path.first.longitude;

  for (final point in path.skip(1)) {
    if (point.latitude < minLat) minLat = point.latitude;
    if (point.latitude > maxLat) maxLat = point.latitude;
    if (point.longitude < minLng) minLng = point.longitude;
    if (point.longitude > maxLng) maxLng = point.longitude;
  }

  return LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2);
}

/// Mappa live usata durante il tracking: segue automaticamente l'ultima posizione registrata.
class TrackingMap extends StatelessWidget {
  const TrackingMap({
    required this.routePoints,
    this.showUserLocation = false,
    super.key,
  });

  final List<RoutePoint> routePoints;
  final bool showUserLocation;

  /// Costruisce la mappa configurata in modalità tracking live.
  @override
  Widget build(BuildContext context) {
    return _RouteMap(
      mapData: buildRouteMapData(routePoints, centerOnBounds: false),
      mapKey: const Key('tracking-google-map'),
      placeholderKey: const Key('tracking-map-placeholder'),
      followLatestPosition: true,
      showUserLocation: showUserLocation,
    );
  }
}

/// Mappa statica usata nel dettaglio attività per mostrare un percorso già completato.
class CompletedRouteMap extends StatelessWidget {
  const CompletedRouteMap({required this.routePoints, super.key});

  final List<RoutePoint> routePoints;

  /// Costruisce la mappa centrata sul percorso salvato senza seguire la posizione utente.
  @override
  Widget build(BuildContext context) {
    return _RouteMap(
      mapData: buildRouteMapData(routePoints, centerOnBounds: true),
      mapKey: const Key('completed-route-google-map'),
      placeholderKey: const Key('completed-route-map-placeholder'),
      followLatestPosition: false,
      showUserLocation: false,
    );
  }
}

/// Widget interno condiviso tra mappa live e mappa completata.
class _RouteMap extends ConsumerStatefulWidget {
  const _RouteMap({
    required this.mapData,
    required this.mapKey,
    required this.placeholderKey,
    required this.followLatestPosition,
    required this.showUserLocation,
  });

  final RouteMapData mapData;
  final Key mapKey;
  final Key placeholderKey;
  final bool followLatestPosition;
  final bool showUserLocation;

  @override
  ConsumerState<_RouteMap> createState() => _RouteMapState();
}

/// Stato della mappa che gestisce il `GoogleMapController` e l'animazione della camera.
class _RouteMapState extends ConsumerState<_RouteMap> {
  GoogleMapController? _mapController;
  LatLng? _lastCameraTarget;

  /// Rilascia il controller nativo di Google Maps alla chiusura del widget.
  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  /// Aggiorna la camera verso l'ultimo punto quando arrivano nuovi punti in modalità live.
  @override
  void didUpdateWidget(covariant _RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.followLatestPosition) {
      _moveCameraToLatest(widget.mapData.latestPosition);
    }
  }

  /// Renderizza `GoogleMap` oppure il placeholder quando `trackingMapEnabledProvider` è `false`.
  @override
  Widget build(BuildContext context) {
    if (!ref.watch(trackingMapEnabledProvider)) {
      final colorScheme = Theme.of(context).colorScheme;
      return SizedBox(
        key: widget.placeholderKey,
        height: 220,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Center(
            child: Text(
              'Anteprima mappa non disponibile',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: GoogleMap(
          key: widget.mapKey,
          initialCameraPosition: widget.mapData.initialCameraPosition,
          myLocationEnabled: widget.showUserLocation,
          myLocationButtonEnabled: widget.showUserLocation,
          mapToolbarEnabled: false,
          zoomControlsEnabled: false,
          polylines: widget.mapData.polylines,
          onMapCreated: (controller) {
            _mapController = controller;
            if (widget.followLatestPosition) {
              _moveCameraToLatest(widget.mapData.latestPosition);
            }
          },
        ),
      ),
    );
  }

  /// Anima la camera verso `latestPosition` evitando spostamenti ridondanti sulla stessa coordinata.
  void _moveCameraToLatest(LatLng? latestPosition) {
    final controller = _mapController;
    if (latestPosition == null ||
        controller == null ||
        (_lastCameraTarget?.latitude == latestPosition.latitude &&
            _lastCameraTarget?.longitude == latestPosition.longitude)) {
      return;
    }

    _lastCameraTarget = latestPosition;
    unawaited(
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(latestPosition, activeRouteCameraZoom),
      ),
    );
  }
}
