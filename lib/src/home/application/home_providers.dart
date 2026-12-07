import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/goals/drift_weekly_goal_repository.dart';
import '../../goals/domain/weekly_goal_progress.dart';
import '../../history/application/history_providers.dart';

/// Provider della data corrente (sovrascrivibile nei test per rendere deterministica la settimana).
final currentDateProvider = Provider<DateTime>((ref) => DateTime.now());

/// Provider che combina obiettivo della settimana corrente e cronologia per calcolare il progresso.
final weeklyGoalProgressProvider = FutureProvider<WeeklyGoalProgress>((
  ref,
) async {
  final today = ref.watch(currentDateProvider);
  final weekStart = weekStartFor(today);
  final goalRepository = ref.watch(weeklyGoalRepositoryProvider);
  final goal = await goalRepository.getWeeklyGoalForWeek(weekStart);
  final workouts = await ref.watch(workoutHistoryProvider.future);

  return calculateWeeklyGoalProgress(
    today: today,
    goal: goal,
    workouts: workouts,
  );
});
