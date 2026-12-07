import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'app_database.g.dart';

// ponytail: provider colocated with AppDatabase instead of a separate 9-line file.
/// Provider singleton del database SQLite locale, chiuso automaticamente al dispose dello scope.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

/// Tabella Drift `workouts` per i riepiloghi delle attività completate.
class WorkoutRecords extends Table {
  @override
  String get tableName => 'workouts';

  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get durationSeconds => integer()();
  RealColumn get distanceMeters => real()();
}

/// Tabella Drift `route_points` per i punti GPS collegati a un workout con `ON DELETE CASCADE`.
class RoutePointRecords extends Table {
  @override
  String get tableName => 'route_points';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get workoutId => integer().customConstraint(
    'NOT NULL REFERENCES workouts(id) ON DELETE CASCADE',
  )();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  DateTimeColumn get timestamp => dateTime()();
}

/// Tabella Drift `weekly_goals` per gli obiettivi settimanali di distanza.
class WeeklyGoalRecords extends Table {
  @override
  String get tableName => 'weekly_goals';

  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get weekStartDate => dateTime()();
  RealColumn get targetDistanceMeters => real()();
}

/// Database SQLite locale dell'app gestito tramite Drift.
@DriftDatabase(tables: [WorkoutRecords, RoutePointRecords, WeeklyGoalRecords])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Costruttore dedicato ai test con executor in-memory.
  AppDatabase.forTesting(super.executor);

  /// Versione corrente dello schema del database.
  @override
  int get schemaVersion => 3;

  /// Strategia di creazione e migrazione dello schema.
  /// Attiva sempre `PRAGMA foreign_keys = ON`, crea le tabelle da zero e gestisce gli upgrade da v1/v2 a v3
  /// ripulendo eventuali punti orfani prima di applicare il vincolo `ON DELETE CASCADE`.
  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (migrator) async {
        await migrator.createAll();
      },
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          await migrator.createTable(weeklyGoalRecords);
        }
        if (from < 3) {
          await customStatement('''
            DELETE FROM route_points
            WHERE NOT EXISTS (
              SELECT 1 FROM workouts
              WHERE workouts.id = route_points.workout_id
            )
          ''');
          // ignore: experimental_member_use
          await migrator.alterTable(TableMigration(routePointRecords));
        }
      },
      beforeOpen: (_) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}

/// Apre la connessione SQLite persistente denominata `fitquest`.
QueryExecutor _openConnection() {
  return driftDatabase(name: 'fitquest');
}
