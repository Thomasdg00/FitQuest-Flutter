import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/goals/drift_weekly_goal_repository.dart';
import '../../domain/workout/workout.dart';
import '../../goals/domain/weekly_goal.dart';
import '../../goals/domain/weekly_goal_progress.dart';
import '../../history/application/history_providers.dart';
import '../../history/presentation/workout_formatters.dart';
import '../application/home_providers.dart';

/// Schermata iniziale con scorciatoia di avvio attività, obiettivo settimanale e ultima attività registrata.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.onStartTracking});

  final VoidCallback? onStartTracking;

  /// Costruisce la dashboard iniziale osservando `weeklyGoalProgressProvider` e `workoutHistoryProvider`.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(weeklyGoalProgressProvider);
    final workouts = ref.watch(workoutHistoryProvider);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    /// Apre il dialog per impostare/modificare l'obiettivo settimanale, salva in metri su DB e ricarica il progresso.
    Future<void> editWeeklyGoal({
      required DateTime weekStartDate,
      double? initialTargetMeters,
    }) async {
      final targetKm = await showDialog<double>(
        context: context,
        builder: (_) =>
            _WeeklyGoalDialog(initialTargetMeters: initialTargetMeters),
      );
      if (targetKm == null || !context.mounted) {
        return;
      }

      await ref
          .read(weeklyGoalRepositoryProvider)
          .setWeeklyGoal(
            WeeklyGoal(
              id: null,
              weekStartDate: weekStartDate,
              targetDistanceMeters: targetKm * 1000,
            ),
          );
      if (!context.mounted) {
        return;
      }
      ref.invalidate(weeklyGoalProgressProvider);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('FitQuest')),
      body: progress.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text("Impossibile caricare l'obiettivo settimanale."),
        ),
        data: (value) => SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              // ponytail: inlined single-use cards instead of 10 private widget classes.
              Card(
                color: colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.directions_run,
                        color: colorScheme.onPrimaryContainer,
                        size: 40,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Pronto per la prossima attività?',
                        style: textTheme.titleMedium?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('home-start-tracking-button'),
                        onPressed: onStartTracking,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Avvia attività'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text('Obiettivo settimanale', style: textTheme.titleLarge),
              const SizedBox(height: 12),
              _buildGoalCard(
                textTheme: textTheme,
                progress: value,
                onEdit: () => editWeeklyGoal(
                  weekStartDate: value.weekStartDate,
                  initialTargetMeters: value.hasGoal
                      ? value.targetDistanceMeters
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              Text('Attività recente', style: textTheme.titleLarge),
              const SizedBox(height: 12),
              workouts.when(
                data: (items) => _buildRecentActivityCard(theme, items),
                loading: () => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (_, _) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text("Impossibile caricare l'attività recente."),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Costruisce la card dell'obiettivo settimanale: stato vuoto con CTA o barra di avanzamento con percentuale.
  Widget _buildGoalCard({
    required TextTheme textTheme,
    required WeeklyGoalProgress progress,
    required VoidCallback onEdit,
  }) {
    if (!progress.hasGoal) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.flag_outlined, size: 40),
              const SizedBox(height: 12),
              Text(
                'Nessun obiettivo settimanale impostato',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Imposta un obiettivo di distanza per questa settimana.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Imposta obiettivo'),
                onPressed: onEdit,
              ),
            ],
          ),
        ),
      );
    }

    final percent = (progress.progressRatio * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatWorkoutDistance(progress.targetDistanceMeters)} obiettivo',
                    style: textTheme.titleMedium,
                  ),
                ),
                Text('$percent%'),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress.progressRatio),
            const SizedBox(height: 16),
            Text(
              '${formatWorkoutDistance(progress.completedDistanceMeters)} percorsi',
            ),
            const SizedBox(height: 8),
            Text(
              progress.isCompleted
                  ? 'Obiettivo settimanale raggiunto'
                  : '${formatWorkoutDistance(progress.remainingDistanceMeters)} rimanenti',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Modifica obiettivo'),
                onPressed: onEdit,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Costruisce la card dell'ultima attività salvata oppure lo stato vuoto se la cronologia non ha voci.
  Widget _buildRecentActivityCard(ThemeData theme, List<Workout> workouts) {
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    if (workouts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.directions_run_outlined, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nessuna attività registrata',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text('Avvia la tua prima attività.'),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final workout = workouts.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.history),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Ultima attività', style: textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(formatWorkoutDateTime(workout.startedAt)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _summaryMetric(
                  icon: Icons.straighten,
                  label: 'Distanza',
                  value: formatWorkoutDistance(workout.distanceMeters),
                  textTheme: textTheme,
                  colorScheme: colorScheme,
                ),
                _summaryMetric(
                  icon: Icons.timer_outlined,
                  label: 'Durata',
                  value: formatWorkoutDuration(workout.duration),
                  textTheme: textTheme,
                  colorScheme: colorScheme,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Costruisce una singola coppia icona + etichetta/valore usata nel riepilogo dell'ultima attività.
  Widget _summaryMetric({
    required IconData icon,
    required String label,
    required String value,
    required TextTheme textTheme,
    required ColorScheme colorScheme,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Text(value, style: textTheme.bodyMedium),
          ],
        ),
      ],
    );
  }
}

/// Dialog modale per inserire o modificare l'obiettivo settimanale in chilometri.
class _WeeklyGoalDialog extends StatefulWidget {
  const _WeeklyGoalDialog({this.initialTargetMeters});

  final double? initialTargetMeters;

  @override
  State<_WeeklyGoalDialog> createState() => _WeeklyGoalDialogState();
}

/// Stato del dialog obiettivo: gestisce il `TextEditingController` e la validazione dell'input.
class _WeeklyGoalDialogState extends State<_WeeklyGoalDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  /// Precompila il campo in km se si sta modificando un obiettivo esistente, rimuovendo zeri finali superflui.
  @override
  void initState() {
    super.initState();
    final meters = widget.initialTargetMeters;
    _controller = TextEditingController(
      text: meters == null
          ? ''
          : (meters / 1000)
                .toStringAsFixed(2)
                .replaceFirst(RegExp(r'\.?0+$'), ''),
    );
  }

  /// Rilascia il controller del campo di testo alla chiusura del dialog.
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Valida il valore inserito (accetta sia punto sia virgola decimale) e chiude il dialog restituendo i km.
  void _save() {
    final input = _controller.text.trim();
    if (input.isEmpty) {
      setState(() => _errorText = 'Inserisci una distanza in km.');
      return;
    }

    final targetKm = double.tryParse(input.replaceAll(',', '.'));
    if (targetKm == null || !targetKm.isFinite) {
      setState(() => _errorText = 'Inserisci una distanza valida.');
      return;
    }
    if (targetKm <= 0) {
      setState(() => _errorText = 'Inserisci una distanza maggiore di 0.');
      return;
    }

    Navigator.of(context).pop(targetKm);
  }

  /// Costruisce `AlertDialog` con campo numerico decimale e pulsanti `Annulla`/`Salva`.
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initialTargetMeters != null
            ? 'Modifica obiettivo settimanale'
            : 'Imposta obiettivo settimanale',
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: 'Distanza obiettivo',
          suffixText: 'km',
          errorText: _errorText,
        ),
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        TextButton(onPressed: _save, child: const Text('Salva')),
      ],
    );
  }
}
