import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/workout/drift_workout_repository.dart';
import '../../domain/workout/route_point.dart';
import '../../domain/workout/workout.dart';

/// Provider asincrono della cronologia completa delle attività salvate.
final workoutHistoryProvider = FutureProvider<List<Workout>>((ref) {
  return ref.watch(workoutRepositoryProvider).getWorkouts();
});

/// Provider parametrizzato per caricare i punti percorso di una specifica attività dato il `workoutId`.
final workoutRoutePointsProvider = FutureProvider.family<List<RoutePoint>, int>(
  (ref, workoutId) {
    return ref
        .watch(workoutRepositoryProvider)
        .getRoutePointsForWorkout(workoutId);
  },
);
