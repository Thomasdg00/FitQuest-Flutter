import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/app_database.dart';
import '../../goals/domain/weekly_goal.dart';

// ponytail: concrete repository without single-impl interface or separate provider file.
/// Provider del repository Drift per gli obiettivi settimanali.
final weeklyGoalRepositoryProvider = Provider<DriftWeeklyGoalRepository>((ref) {
  return DriftWeeklyGoalRepository(ref.watch(appDatabaseProvider));
});

/// Repository locale per salvare e leggere l'obiettivo settimanale associato a una data di inizio settimana.
class DriftWeeklyGoalRepository {
  DriftWeeklyGoalRepository(this._database);

  final AppDatabase _database;

  /// Inserisce un nuovo obiettivo settimanale o aggiorna quello già presente per la stessa settimana.
  /// Normalizza la data al solo giorno locale prima di verificare l'esistenza del record.
  Future<void> setWeeklyGoal(WeeklyGoal goal) async {
    final weekStartDate = _dateOnly(goal.weekStartDate);
    final existing = await getWeeklyGoalForWeek(weekStartDate);

    if (existing == null) {
      await _database
          .into(_database.weeklyGoalRecords)
          .insert(
            WeeklyGoalRecordsCompanion.insert(
              weekStartDate: weekStartDate,
              targetDistanceMeters: goal.targetDistanceMeters,
            ),
          );
      return;
    }

    await (_database.update(
      _database.weeklyGoalRecords,
    )..where((table) => table.id.equals(existing.id!))).write(
      WeeklyGoalRecordsCompanion(
        weekStartDate: Value(weekStartDate),
        targetDistanceMeters: Value(goal.targetDistanceMeters),
      ),
    );
  }

  /// Restituisce l'obiettivo salvato per la settimana che inizia in `weekStartDate`, oppure `null` se assente.
  Future<WeeklyGoal?> getWeeklyGoalForWeek(DateTime weekStartDate) async {
    final query = _database.select(_database.weeklyGoalRecords)
      ..where((table) => table.weekStartDate.equals(_dateOnly(weekStartDate)))
      ..limit(1);

    final row = await query.getSingleOrNull();
    if (row == null) {
      return null;
    }

    return WeeklyGoal(
      id: row.id,
      weekStartDate: _dateOnly(row.weekStartDate),
      targetDistanceMeters: row.targetDistanceMeters,
    );
  }

  /// Azzeramento dell'orario: restituisce la mezzanotte locale della data fornita.
  DateTime _dateOnly(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}
