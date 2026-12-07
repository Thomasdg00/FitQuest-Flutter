import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/workout/drift_workout_repository.dart';
import '../../domain/workout/workout.dart';
import '../../map/presentation/tracking_map.dart';
import '../application/history_providers.dart';
import 'workout_formatters.dart';

/// Schermata di dettaglio di una singola attività con riepilogo metriche, mappa del percorso ed eliminazione.
class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({required this.workout, super.key});

  final Workout workout;

  /// Carica i punti del percorso tramite `workoutRoutePointsProvider` e costruisce riepilogo e mappa.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workoutId = workout.id;
    final routePoints = workoutId == null
        ? null
        : ref.watch(workoutRoutePointsProvider(workoutId));
    final textTheme = Theme.of(context).textTheme;

    Widget summaryRow(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 88, child: Text(label, style: textTheme.labelLarge)),
          Expanded(child: Text(value)),
        ],
      ),
    );

    const emptyRouteText = Text('Nessun percorso salvato per questa attività.');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dettagli attività'),
        actions: [
          if (workoutId != null)
            IconButton(
              key: const Key('delete-workout-button'),
              tooltip: 'Elimina attività',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref, workoutId),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            formatWorkoutDateTime(workout.startedAt),
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          summaryRow('Durata', formatWorkoutDuration(workout.duration)),
          summaryRow('Distanza', formatWorkoutDistance(workout.distanceMeters)),
          const SizedBox(height: 24),
          Text('Percorso salvato', style: textTheme.titleMedium),
          const SizedBox(height: 12),
          if (routePoints == null)
            emptyRouteText
          else
            routePoints.when(
              data: (points) => points.isEmpty
                  ? emptyRouteText
                  : CompletedRouteMap(routePoints: points),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) =>
                  const Text('Impossibile caricare il percorso salvato.'),
            ),
        ],
      ),
    );
  }

  /// Chiede conferma tramite dialog, elimina l'attività su DB, invalida i provider di cronologia e torna indietro.
  /// In caso di errore resta sulla schermata e mostra una `SnackBar` di avviso.
  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    int workoutId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminare attività?'),
        content: const Text(
          'Questa operazione eliminerà anche il percorso salvato.',
        ),
        actions: [
          TextButton(
            key: const Key('cancel-delete-workout-button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            key: const Key('confirm-delete-workout-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      await ref.read(workoutRepositoryProvider).deleteWorkout(workoutId);
      ref.invalidate(workoutHistoryProvider);
      ref.invalidate(workoutRoutePointsProvider(workoutId));

      if (!context.mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Attività eliminata.')),
      );
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text("Impossibile eliminare l'attività.")),
      );
    }
  }
}
