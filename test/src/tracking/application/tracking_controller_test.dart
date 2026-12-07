import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitquest/src/data/workout/drift_workout_repository.dart';
import 'package:fitquest/src/domain/workout/route_point.dart';
import 'package:fitquest/src/domain/workout/workout.dart';
import 'package:fitquest/src/tracking/application/tracking_providers.dart';
import 'package:fitquest/src/tracking/application/tracking_state.dart';
import 'package:fitquest/src/tracking/data/geolocator_location_tracker.dart';

void main() {
  test('initial state is stopped', () {
    final container = _container();
    final state = container.read(trackingControllerProvider);

    expect(state.status, TrackingStatus.stopped);
    expect(state.startedAt, isNull);
    expect(state.elapsedDuration, Duration.zero);
    expect(state.distanceMeters, 0);
    expect(state.routePoints, isEmpty);
  });

  test('start moves to running', () async {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final container = _container(clock: () => startedAt);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();

    final state = container.read(trackingControllerProvider);
    expect(state.status, TrackingStatus.running);
    expect(state.startedAt, startedAt);
    expect(
      notifier.elapsedAt(startedAt.add(const Duration(minutes: 3))),
      const Duration(minutes: 3),
    );
  });

  test('pause moves to paused', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final container = _container(clock: () => now);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    now = now.add(const Duration(minutes: 5));
    notifier.pause();

    final state = container.read(trackingControllerProvider);
    expect(state.status, TrackingStatus.paused);
    expect(state.elapsedDuration, const Duration(minutes: 5));
  });

  test('resume moves back to running', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final container = _container(clock: () => now);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    now = now.add(const Duration(minutes: 5));
    notifier.pause();
    now = now.add(const Duration(minutes: 4));
    notifier.resume();

    expect(
      container.read(trackingControllerProvider).status,
      TrackingStatus.running,
    );
    expect(
      notifier.elapsedAt(now.add(const Duration(minutes: 2))),
      const Duration(minutes: 7),
    );
  });

  test('elapsed duration excludes paused time', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final container = _container(clock: () => now);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    now = now.add(const Duration(minutes: 5));
    notifier.pause();
    now = now.add(const Duration(minutes: 10));
    notifier.resume();
    final elapsed = notifier.elapsedAt(now.add(const Duration(minutes: 5)));

    expect(elapsed, const Duration(minutes: 10));
  });

  test('points added while paused are ignored', () async {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final tracker = _FakeLocationTracker();
    final container = _container(clock: () => startedAt, tracker: tracker);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    notifier.pause();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6160,
        longitude: 13.5191,
        timestamp: startedAt.add(const Duration(minutes: 2)),
      ),
    );

    expect(container.read(trackingControllerProvider).routePoints, hasLength(1));
  });

  test('distance increases when valid points are added', () async {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final tracker = _FakeLocationTracker();
    final container = _container(clock: () => startedAt, tracker: tracker);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6160,
        longitude: 13.5191,
        timestamp: startedAt.add(const Duration(seconds: 15)),
      ),
    );

    final state = container.read(trackingControllerProvider);
    expect(state.routePoints, hasLength(2));
    expect(state.distanceMeters, closeTo(27.4, 1));
  });

  test('invalid and duplicate points are ignored', () async {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final tracker = _FakeLocationTracker();
    final container = _container(clock: () => startedAt, tracker: tracker);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 95,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 10)),
      ),
    );
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 20)),
      ),
    );

    final state = container.read(trackingControllerProvider);
    expect(state.routePoints, hasLength(1));
    expect(state.distanceMeters, 0);
  });

  test('stopAndSave finalizes and saves workout atomically', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final startedAt = now;
    final tracker = _FakeLocationTracker();
    final repository = _FakeWorkoutRepository();
    final container = _container(
      clock: () => now,
      tracker: tracker,
      repository: repository,
    );
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6160,
        longitude: 13.5191,
        timestamp: startedAt.add(const Duration(seconds: 15)),
      ),
    );
    now = startedAt.add(const Duration(minutes: 12));
    final message = await notifier.stopAndSave();

    expect(message, 'Attività salvata.');
    expect(
      container.read(trackingControllerProvider).status,
      TrackingStatus.stopped,
    );
    expect(repository.saveWorkoutWithRoutePointsCount, 1);
    expect(repository.workouts, hasLength(1));
    expect(repository.workouts.single.startedAt, startedAt);
    expect(repository.workouts.single.duration, const Duration(minutes: 12));
    expect(repository.workouts.single.distanceMeters, closeTo(27.4, 1));
    expect(repository.routePoints, hasLength(2));
    expect(repository.routePoints.first.workoutId, 42);
    expect(repository.routePoints.first.latitude, 43.6158);
    expect(repository.routePoints.last.longitude, 13.5191);
  });

  test('stopAndSave from paused excludes paused time', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final startedAt = now;
    final tracker = _FakeLocationTracker();
    final repository = _FakeWorkoutRepository();
    final container = _container(
      clock: () => now,
      tracker: tracker,
      repository: repository,
    );
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    now = startedAt.add(const Duration(minutes: 5));
    notifier.pause();
    now = startedAt.add(const Duration(minutes: 12));
    await notifier.stopAndSave();

    expect(repository.workouts.single.duration, const Duration(minutes: 5));
    expect(
      container.read(trackingControllerProvider).status,
      TrackingStatus.stopped,
    );
  });

  test('duplicate start does not reset an active session', () async {
    var now = DateTime.utc(2026, 1, 1, 8);
    final startedAt = now;
    final tracker = _FakeLocationTracker();
    final container = _container(clock: () => now, tracker: tracker);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    tracker.addPosition(
      RoutePoint(
        latitude: 43.6158,
        longitude: 13.5189,
        timestamp: startedAt.add(const Duration(seconds: 5)),
      ),
    );
    now = startedAt.add(const Duration(minutes: 10));
    await notifier.start();

    final state = container.read(trackingControllerProvider);
    expect(state.status, TrackingStatus.running);
    expect(state.startedAt, startedAt);
    expect(state.routePoints, hasLength(1));
    expect(
      notifier.elapsedAt(startedAt.add(const Duration(minutes: 11))),
      const Duration(minutes: 11),
    );
  });

  test('stopping without points does not save or crash', () async {
    final startedAt = DateTime.utc(2026, 1, 1, 8);
    final repository = _FakeWorkoutRepository();
    final container = _container(clock: () => startedAt, repository: repository);
    final notifier = container.read(trackingControllerProvider.notifier);

    await notifier.start();
    final message = await notifier.stopAndSave();

    expect(message, 'Attività vuota non salvata.');
    expect(repository.workouts, isEmpty);
  });

  test('stopAndSave from stopped is safe', () async {
    final container = _container();
    final notifier = container.read(trackingControllerProvider.notifier);

    final message = await notifier.stopAndSave();

    expect(message, 'Nessuna attività attiva da salvare.');
    expect(
      container.read(trackingControllerProvider).status,
      TrackingStatus.stopped,
    );
  });
}

ProviderContainer _container({
  DateTime Function()? clock,
  _FakeLocationTracker? tracker,
  _FakeWorkoutRepository? repository,
}) {
  final fakeTracker = tracker ?? _FakeLocationTracker();
  final container = ProviderContainer(
    overrides: [
      locationTrackerProvider.overrideWithValue(fakeTracker),
      if (clock != null) trackingClockProvider.overrideWithValue(clock),
      if (repository != null)
        workoutRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(fakeTracker.dispose);
  return container;
}

class _FakeLocationTracker implements GeolocatorLocationTracker {
  final _positions = StreamController<RoutePoint>.broadcast(sync: true);

  @override
  Future<LocationTrackingAvailability> checkAvailability() async {
    return LocationTrackingAvailability.available;
  }

  @override
  Future<LocationTrackingAvailability> requestPermission() async {
    return LocationTrackingAvailability.available;
  }

  @override
  Stream<RoutePoint> get positionStream => _positions.stream;

  void addPosition(RoutePoint point) => _positions.add(point);

  Future<void> dispose() => _positions.close();
}

class _FakeWorkoutRepository implements DriftWorkoutRepository {
  final workouts = <Workout>[];
  final routePoints = <RoutePoint>[];
  int saveWorkoutWithRoutePointsCount = 0;

  @override
  Future<List<RoutePoint>> getRoutePointsForWorkout(int workoutId) async {
    return routePoints
        .where((point) => point.workoutId == workoutId)
        .toList(growable: false);
  }

  @override
  Future<List<Workout>> getWorkouts() async {
    return List.unmodifiable(workouts);
  }

  @override
  Future<void> insertRoutePoints(List<RoutePoint> routePoints) {
    throw StateError('stopAndSave must use atomic save.');
  }

  @override
  Future<int> insertWorkout(Workout workout) {
    throw StateError('stopAndSave must use atomic save.');
  }

  @override
  Future<int> saveWorkoutWithRoutePoints(
    Workout workout,
    List<RoutePoint> Function(int workoutId) routePointsForWorkout,
  ) async {
    saveWorkoutWithRoutePointsCount += 1;
    workouts.add(workout);
    routePoints.addAll(routePointsForWorkout(42));
    return 42;
  }

  @override
  Future<void> deleteWorkout(int workoutId) {
    throw UnimplementedError('Tests do not delete workouts.');
  }
}
