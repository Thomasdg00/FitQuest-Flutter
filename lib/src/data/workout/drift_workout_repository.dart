import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/workout/route_point.dart';
import '../../domain/workout/workout.dart';
import '../local/app_database.dart';

// ponytail: concrete repository without single-impl interface or separate provider file.
/// Provider del repository Drift per attività e percorsi.
final workoutRepositoryProvider = Provider<DriftWorkoutRepository>((ref) {
  return DriftWorkoutRepository(ref.watch(appDatabaseProvider));
});

/// Repository locale per operazioni CRUD su attività (`workouts`) e punti GPS (`route_points`).
class DriftWorkoutRepository {
  DriftWorkoutRepository(this._database);

  final AppDatabase _database;

  /// Inserisce un'attività nel database normalizzando `startedAt` in UTC e restituisce l'ID generato.
  Future<int> insertWorkout(Workout workout) {
    return _database
        .into(_database.workoutRecords)
        .insert(
          WorkoutRecordsCompanion.insert(
            startedAt: workout.startedAt.toUtc(),
            durationSeconds: workout.duration.inSeconds,
            distanceMeters: workout.distanceMeters,
          ),
        );
  }

  /// Inserisce in batch tutti i punti GPS forniti; non fa nulla se la lista è vuota.
  Future<void> insertRoutePoints(List<RoutePoint> routePoints) async {
    if (routePoints.isEmpty) {
      return;
    }

    await _database.batch((batch) {
      batch.insertAll(
        _database.routePointRecords,
        routePoints.map(_toRoutePointCompanion).toList(growable: false),
      );
    });
  }

  /// Salva attività e relativi punti percorso in un'unica transazione atomica.
  /// Inserisce prima il workout per ottenere il `workoutId`, poi genera e inserisce i punti associati.
  Future<int> saveWorkoutWithRoutePoints(
    Workout workout,
    List<RoutePoint> Function(int workoutId) routePointsForWorkout,
  ) {
    return _database.transaction(() async {
      final workoutId = await insertWorkout(workout);
      await insertRoutePoints(routePointsForWorkout(workoutId));
      return workoutId;
    });
  }

  /// Recupera tutte le attività salvate ordinate dalla più recente alla più vecchia.
  Future<List<Workout>> getWorkouts() async {
    final query = _database.select(_database.workoutRecords)
      ..orderBy([
        (table) =>
            OrderingTerm(expression: table.startedAt, mode: OrderingMode.desc),
      ]);

    final rows = await query.get();
    return rows.map(_toWorkout).toList(growable: false);
  }

  /// Recupera tutti i punti GPS di una specifica attività ordinati cronologicamente per `timestamp`.
  Future<List<RoutePoint>> getRoutePointsForWorkout(int workoutId) async {
    final query = _database.select(_database.routePointRecords)
      ..where((table) => table.workoutId.equals(workoutId))
      ..orderBy([(table) => OrderingTerm(expression: table.timestamp)]);

    final rows = await query.get();
    return rows.map(_toRoutePoint).toList(growable: false);
  }

  /// Elimina un'attività per ID; i relativi punti percorso vengono rimossi tramite `ON DELETE CASCADE`.
  Future<void> deleteWorkout(int workoutId) async {
    await (_database.delete(
      _database.workoutRecords,
    )..where((table) => table.id.equals(workoutId))).go();
  }

  /// Converte una riga `WorkoutRecord` di Drift nel modello di dominio `Workout`.
  static Workout _toWorkout(WorkoutRecord row) {
    return Workout(
      id: row.id,
      startedAt: row.startedAt.toUtc(),
      duration: Duration(seconds: row.durationSeconds),
      distanceMeters: row.distanceMeters,
    );
  }

  /// Converte una riga `RoutePointRecord` di Drift nel modello di dominio `RoutePoint`.
  static RoutePoint _toRoutePoint(RoutePointRecord row) {
    return RoutePoint(
      id: row.id,
      workoutId: row.workoutId,
      latitude: row.latitude,
      longitude: row.longitude,
      timestamp: row.timestamp.toUtc(),
    );
  }

  /// Converte un `RoutePoint` nel companion Drift pronto per l'inserimento.
  static RoutePointRecordsCompanion _toRoutePointCompanion(RoutePoint point) {
    return RoutePointRecordsCompanion.insert(
      workoutId: point.workoutId!,
      latitude: point.latitude,
      longitude: point.longitude,
      timestamp: point.timestamp.toUtc(),
    );
  }
}
