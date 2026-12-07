import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../history/presentation/workout_formatters.dart';
import '../../map/presentation/tracking_map.dart';
import '../application/tracking_providers.dart';
import '../application/tracking_state.dart';

/// Schermata principale di tracciamento GPS con mappa live e pannello di controllo inferiore.
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

/// Stato della schermata che gestisce il timer periodico di aggiornamento del cronometro UI.
class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  Timer? _elapsedTimer;

  /// Ferma il timer di aggiornamento quando la schermata viene distrutta.
  @override
  void dispose() {
    _cancelElapsedTimer();
    super.dispose();
  }

  /// Costruisce mappa a schermo intero e pannello inferiore con stato, metriche, banner GPS e pulsanti.
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackingControllerProvider);
    _syncElapsedTimer(state);

    final locationMessage = ref.watch(trackingLocationMessageProvider);
    final controller = ref.read(trackingControllerProvider.notifier);
    final elapsed = controller.elapsedAt(ref.read(trackingClockProvider)());
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final sheetMaxHeight = MediaQuery.sizeOf(context).height * 0.52;

    return Scaffold(
      appBar: AppBar(title: const Text('Attività')),
      body: Stack(
        children: [
          Positioned.fill(
            child: TrackingMap(
              routePoints: state.routePoints,
              showUserLocation: false,
            ),
          ),
          // ponytail: inlined single-use sheet sections instead of 9 private widget classes.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Material(
              color: colorScheme.surfaceContainerHigh,
              elevation: 8,
              shadowColor: colorScheme.shadow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: sheetMaxHeight),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: const SizedBox(width: 40, height: 4),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sessione corrente',
                                    style: textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Stato',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Text(
                                  _statusLabel(state.status),
                                  key: const Key('tracking-status-text'),
                                  style: textTheme.labelLarge?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _buildMetrics(
                          textTheme: textTheme,
                          colorScheme: colorScheme,
                          elapsed: elapsed,
                          distanceMeters: state.distanceMeters,
                        ),
                        if (locationMessage != null) ...[
                          const SizedBox(height: 14),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                locationMessage,
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        _buildActions(context, state, controller),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Costruisce la riga adattiva delle metriche (Tempo e Distanza) usando `LayoutBuilder` per schermi stretti.
  Widget _buildMetrics({
    required TextTheme textTheme,
    required ColorScheme colorScheme,
    required Duration elapsed,
    required double distanceMeters,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;
        final spacing = compact ? 12.0 : 16.0;
        final itemWidth = compact
            ? constraints.maxWidth
            : (constraints.maxWidth - spacing) / 2;

        Widget metric(String label, String value) => SizedBox(
          width: itemWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: textTheme.titleLarge),
              ),
            ],
          ),
        );

        return Wrap(
          spacing: spacing,
          runSpacing: 12,
          children: [
            metric('Tempo', _formatDuration(elapsed)),
            metric('Distanza', formatWorkoutDistance(distanceMeters)),
          ],
        );
      },
    );
  }

  /// Costruisce i pulsanti di controllo in base allo stato: `Avvia` se ferma, `Pausa`/`Riprendi` + `Termina` se attiva.
  Widget _buildActions(
    BuildContext context,
    TrackingState state,
    TrackingControllerNotifier controller,
  ) {
    if (state.isStopped) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const Key('tracking-start-button'),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Avvia attività'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final message = await controller.start();
            if (!messenger.mounted || message == null) return;
            _showTrackingFeedback(messenger, message);
          },
        ),
      );
    }

    final stopButton = OutlinedButton.icon(
      key: const Key('tracking-stop-button'),
      icon: const Icon(Icons.stop),
      label: const Text('Termina'),
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        final message = await controller.stopAndSave();
        if (!messenger.mounted) return;
        _showTrackingFeedback(messenger, message);
      },
    );

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            key: Key(
              state.isPaused
                  ? 'tracking-resume-button'
                  : 'tracking-pause-button',
            ),
            icon: Icon(state.isPaused ? Icons.play_arrow : Icons.pause),
            label: Text(state.isPaused ? 'Riprendi' : 'Pausa'),
            onPressed: state.isPaused ? controller.resume : controller.pause,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: stopButton),
      ],
    );
  }

  /// Avvia un `Timer.periodic` da 1 secondo quando la sessione è `running` e lo cancella negli altri stati.
  void _syncElapsedTimer(TrackingState trackingState) {
    if (trackingState.isRunning) {
      _elapsedTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (!ref.read(trackingControllerProvider).isRunning) {
          _cancelElapsedTimer();
          return;
        }
        setState(() {});
      });
      return;
    }

    _cancelElapsedTimer();
  }

  /// Cancella e azzera il timer di aggiornamento del cronometro.
  void _cancelElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }
}

/// Mostra una `SnackBar` di feedback sostituendo l'eventuale messaggio precedente.
void _showTrackingFeedback(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, key: const Key('tracking-feedback-message')),
      ),
    );
}

/// Restituisce l'etichetta localizzata in italiano per lo stato della sessione.
String _statusLabel(TrackingStatus status) {
  return switch (status) {
    TrackingStatus.stopped => 'Ferma',
    TrackingStatus.running => 'In corso',
    TrackingStatus.paused => 'In pausa',
  };
}

/// Formatta la durata del cronometro nel formato fisso `HH:mm:ss`.
String _formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ Duration.secondsPerHour;
  final minutes = (totalSeconds % Duration.secondsPerHour) ~/ 60;
  final seconds = totalSeconds % 60;
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
}
