import 'package:flutter_test/flutter_test.dart';

import 'package:fitquest/src/domain/workout/route_point.dart';
import 'package:fitquest/src/map/presentation/tracking_map.dart';

void main() {
  test('empty route uses fallback camera and no polyline', () {
    final mapData = buildRouteMapData(const [], centerOnBounds: false);

    expect(mapData.path, isEmpty);
    expect(mapData.polylines, isEmpty);
    expect(mapData.latestPosition, isNull);
    expect(mapData.initialCameraPosition.target.latitude, 43.6158);
    expect(mapData.initialCameraPosition.target.longitude, 13.5189);
    expect(mapData.initialCameraPosition.zoom, fallbackCameraZoom);
  });

  test('live route points convert to LatLng path and one active polyline', () {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final mapData = buildRouteMapData([
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt,
      ),
      RoutePoint(
        latitude: 43.6160,
        longitude: 13.5191,
        timestamp: startedAt.add(const Duration(seconds: 10)),
      ),
    ], centerOnBounds: false);

    expect(mapData.path, hasLength(2));
    expect(mapData.path.first.latitude, 43.6158);
    expect(mapData.path.first.longitude, 13.5189);
    expect(mapData.latestPosition, mapData.path.last);
    expect(mapData.initialCameraPosition.target, mapData.path.last);
    expect(mapData.initialCameraPosition.zoom, activeRouteCameraZoom);
    expect(mapData.polylines, hasLength(1));

    final polyline = mapData.polylines.single;
    expect(polyline.polylineId.value, activeRoutePolylineId);
    expect(polyline.points, mapData.path);
    expect(polyline.width, 5);
  });

  test('saved route centers camera on route bounds', () {
    final mapData = buildRouteMapData([
      RoutePoint(
        id: 1,
        workoutId: 9,
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: DateTime.utc(2026, 1, 1, 8),
      ),
      RoutePoint(
        id: 2,
        workoutId: 9,
        latitude: 43.6162,
        longitude: 13.5195,
        timestamp: DateTime.utc(2026, 1, 1, 8, 1),
      ),
    ], centerOnBounds: true);

    expect(mapData.path, hasLength(2));
    expect(mapData.latestPosition, mapData.path.last);
    expect(
      mapData.initialCameraPosition.target.latitude,
      closeTo(43.6160, 0.000001),
    );
    expect(
      mapData.initialCameraPosition.target.longitude,
      closeTo(13.5192, 0.000001),
    );
    expect(mapData.initialCameraPosition.zoom, savedRouteCameraZoom);
    expect(mapData.polylines, hasLength(1));
  });

  test('saved one-point route uses point as camera target', () {
    final mapData = buildRouteMapData([
      RoutePoint(
        id: 1,
        workoutId: 9,
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: DateTime.utc(2026, 1, 1, 8),
      ),
    ], centerOnBounds: true);

    expect(mapData.path, hasLength(1));
    expect(mapData.latestPosition, mapData.path.single);
    expect(mapData.initialCameraPosition.target, mapData.path.single);
    expect(mapData.polylines, hasLength(1));
  });
}
