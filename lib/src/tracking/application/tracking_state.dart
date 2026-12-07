import '../../domain/workout/route_point.dart';

/// Stati possibili di una sessione di tracciamento.
enum TrackingStatus { stopped, running, paused }

/// Stato immutabile della sessione di tracking corrente (tempo, distanza, punti GPS).
class TrackingState {
  TrackingState({
    required this.status,
    required this.startedAt,
    required this.elapsedDuration,
    required this.activeStartedAt,
    required List<RoutePoint> routePoints,
    required this.distanceMeters,
  }) : routePoints = List.unmodifiable(routePoints);

  /// Crea lo stato iniziale fermo con contatori azzerati e percorso vuoto.
  factory TrackingState.stopped() {
    return TrackingState(
      status: TrackingStatus.stopped,
      startedAt: null,
      elapsedDuration: Duration.zero,
      activeStartedAt: null,
      routePoints: const [],
      distanceMeters: 0,
    );
  }

  final TrackingStatus status;
  final DateTime? startedAt;
  final Duration elapsedDuration;
  final DateTime? activeStartedAt;
  final List<RoutePoint> routePoints;
  final double distanceMeters;

  /// Indica se nessuna sessione è attiva.
  bool get isStopped => status == TrackingStatus.stopped;

  /// Indica se il tracciamento è attualmente in esecuzione.
  bool get isRunning => status == TrackingStatus.running;

  /// Indica se la sessione è in pausa.
  bool get isPaused => status == TrackingStatus.paused;

  /// Calcola la durata attiva complessiva all'istante `timestamp`.
  /// Somma a `elapsedDuration` il tempo trascorso da `activeStartedAt` solo se la sessione è in corso.
  Duration elapsedAt(DateTime timestamp) {
    if (!isRunning || activeStartedAt == null) {
      return elapsedDuration;
    }

    final activeDelta = timestamp.difference(activeStartedAt!);
    if (activeDelta.isNegative) {
      return elapsedDuration;
    }

    return elapsedDuration + activeDelta;
  }
}
