import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/workout/drift_workout_repository.dart';
import '../../domain/workout/route_point.dart';
import '../../domain/workout/workout.dart';
import '../../history/application/history_providers.dart';
import '../data/geolocator_location_tracker.dart';
import 'tracking_state.dart';

/// Provider del tracker GPS (sovrascrivibile nei test con un fake).
final locationTrackerProvider = Provider<GeolocatorLocationTracker>((ref) {
  return const GeolocatorLocationTracker();
});

/// Provider della funzione clock usata per calcolare timestamp e durate in modo testabile.
final trackingClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

/// Messaggio di stato/errore GPS mostrato nel banner della schermata di tracking.
final trackingLocationMessageProvider = StateProvider<String?>((ref) => null);

/// Provider principale dello stato e del controller della sessione di tracking.
final trackingControllerProvider =
    NotifierProvider<TrackingControllerNotifier, TrackingState>(
      TrackingControllerNotifier.new,
    );

/// Controller Riverpod che gestisce ciclo di vita della sessione, stream GPS, calcolo distanza e salvataggio su DB.
class TrackingControllerNotifier extends Notifier<TrackingState> {
  StreamSubscription<RoutePoint>? _locationSubscription;

  /// Inizializza lo stato fermo e registra la cancellazione dello stream GPS al dispose.
  @override
  TrackingState build() {
    ref.onDispose(() {
      final subscription = _locationSubscription;
      _locationSubscription = null;
      if (subscription != null) {
        unawaited(subscription.cancel());
      }
    });
    return TrackingState.stopped();
  }

  /// Avvia una nuova sessione di tracking e sottoscrive lo stream GPS.
  /// Ignora chiamate duplicate se la sessione è già attiva; restituisce un messaggio di errore se il GPS non è disponibile.
  Future<String?> start() async {
    if (!state.isStopped) {
      return null;
    }

    _clearLocationMessage();
    final timestamp = _nowUtc();
    state = TrackingState(
      status: TrackingStatus.running,
      startedAt: timestamp,
      elapsedDuration: Duration.zero,
      activeStartedAt: timestamp,
      routePoints: const [],
      distanceMeters: 0,
    );

    return _startLocationTracking();
  }

  /// Mette in pausa la sessione congelando la durata accumulata fino all'istante corrente.
  void pause() {
    if (!state.isRunning) {
      return;
    }

    state = TrackingState(
      status: TrackingStatus.paused,
      startedAt: state.startedAt,
      elapsedDuration: state.elapsedAt(_nowUtc()),
      activeStartedAt: null,
      routePoints: state.routePoints,
      distanceMeters: state.distanceMeters,
    );
  }

  /// Riprende una sessione in pausa riavviando il conteggio del tempo attivo da `now`.
  void resume() {
    if (!state.isPaused) {
      return;
    }

    state = TrackingState(
      status: TrackingStatus.running,
      startedAt: state.startedAt,
      elapsedDuration: state.elapsedDuration,
      activeStartedAt: _nowUtc(),
      routePoints: state.routePoints,
      distanceMeters: state.distanceMeters,
    );
  }

  /// Termina la sessione corrente, chiude lo stream GPS e salva l'attività su Drift.
  /// Evita il salvataggio se la sessione è vuota (nessun punto e distanza 0), invalida la cronologia e restituisce il feedback per la UI.
  Future<String> stopAndSave() async {
    final startedAt = state.startedAt;
    if (state.isStopped || startedAt == null) {
      _clearLocationMessage();
      _cancelLocationSubscriptionInBackground();
      return 'Nessuna attività attiva da salvare.';
    }

    final duration = state.isRunning
        ? state.elapsedAt(_nowUtc())
        : state.elapsedDuration;
    final distanceMeters = state.distanceMeters;
    final routePoints = state.routePoints;

    _clearLocationMessage();
    state = TrackingState.stopped();
    _cancelLocationSubscriptionInBackground();

    if (routePoints.isEmpty && distanceMeters == 0) {
      return 'Attività vuota non salvata.';
    }

    final workout = Workout(
      id: null,
      startedAt: startedAt,
      duration: duration,
      distanceMeters: distanceMeters,
    );

    try {
      await ref
          .read(workoutRepositoryProvider)
          .saveWorkoutWithRoutePoints(
            workout,
            (workoutId) => [
              for (final point in routePoints)
                RoutePoint(
                  id: null,
                  workoutId: workoutId,
                  latitude: point.latitude,
                  longitude: point.longitude,
                  timestamp: point.timestamp,
                ),
            ],
          );
      ref.invalidate(workoutHistoryProvider);
      return 'Attività salvata.';
    } catch (_) {
      return "Impossibile salvare l'attività.";
    }
  }

  /// Calcola la durata attiva trascorsa fino a `timestamp` (convertito in UTC).
  Duration elapsedAt(DateTime timestamp) {
    return state.elapsedAt(timestamp.toUtc());
  }

  /// Verifica permessi/servizio GPS e si mette in ascolto di `positionStream`.
  /// In caso di indisponibilità o eccezione memorizza un messaggio leggibile in `trackingLocationMessageProvider`.
  Future<String?> _startLocationTracking() async {
    await _cancelLocationSubscription();

    final tracker = ref.read(locationTrackerProvider);
    final availability = await _ensureLocationAvailable(tracker);
    if (availability != LocationTrackingAvailability.available) {
      final message = _messageForAvailability(availability);
      _setLocationMessage(message);
      return message;
    }

    if (!state.isRunning) {
      return null;
    }

    try {
      _locationSubscription = tracker.positionStream.listen(
        _recordPoint,
        onError: _handleLocationStreamError,
      );
    } catch (_) {
      const message =
          'Aggiornamenti posizione interrotti. Controlla il GPS e riprova.';
      _setLocationMessage(message);
      return message;
    }

    _clearLocationMessage();
    return null;
  }

  /// Controlla la disponibilità GPS e, se il permesso è negato, ne richiede l'autorizzazione all'utente.
  Future<LocationTrackingAvailability> _ensureLocationAvailable(
    GeolocatorLocationTracker tracker,
  ) async {
    try {
      final current = await tracker.checkAvailability();
      if (current != LocationTrackingAvailability.permissionDenied) {
        return current;
      }
      return await tracker.requestPermission();
    } catch (_) {
      return LocationTrackingAvailability.unavailable;
    }
  }

  /// Registra un nuovo punto GPS se la sessione è attiva, le coordinate sono valide e la posizione è cambiata.
  /// Incrementa `distanceMeters` calcolando la distanza geodetica tramite `Geolocator.distanceBetween`.
  void _recordPoint(RoutePoint fix) {
    if (!state.isRunning ||
        !_isValidCoordinate(fix.latitude, fix.longitude)) {
      return;
    }

    final point = RoutePoint(
      latitude: fix.latitude,
      longitude: fix.longitude,
      timestamp: fix.timestamp.toUtc(),
    );

    final existingPoints = state.routePoints;
    if (existingPoints.isNotEmpty &&
        existingPoints.last.latitude == point.latitude &&
        existingPoints.last.longitude == point.longitude) {
      return;
    }

    final distanceDelta = existingPoints.isEmpty
        ? 0.0
        : Geolocator.distanceBetween(
            existingPoints.last.latitude,
            existingPoints.last.longitude,
            point.latitude,
            point.longitude,
          );

    state = TrackingState(
      status: state.status,
      startedAt: state.startedAt,
      elapsedDuration: state.elapsedDuration,
      activeStartedAt: state.activeStartedAt,
      routePoints: [...existingPoints, point],
      distanceMeters: state.distanceMeters + distanceDelta,
    );
  }

  /// Gestisce eventuali errori dello stream GPS mostrando un avviso e chiudendo la sottoscrizione.
  void _handleLocationStreamError(Object error, StackTrace stackTrace) {
    _setLocationMessage(
      'Aggiornamenti posizione interrotti. Controlla il GPS e riprova.',
    );
    final subscription = _locationSubscription;
    _locationSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  /// Restituisce il messaggio utente in italiano corrispondente allo stato di disponibilità GPS.
  String _messageForAvailability(LocationTrackingAvailability availability) {
    return switch (availability) {
      LocationTrackingAvailability.available => '',
      LocationTrackingAvailability.serviceDisabled =>
        'Servizio di posizione disattivato. Attiva il GPS per tracciare il percorso.',
      LocationTrackingAvailability.permissionDenied =>
        'Permesso di posizione negato. Concedi il permesso per tracciare il percorso.',
      LocationTrackingAvailability.permissionDeniedForever =>
        'Permesso di posizione negato in modo permanente. Attivalo dalle impostazioni Android per tracciare il percorso.',
      LocationTrackingAvailability.unavailable =>
        'Posizione non disponibile. Controlla il GPS e riprova.',
    };
  }

  /// Restituisce l'istante corrente in UTC usando `trackingClockProvider`.
  DateTime _nowUtc() => ref.read(trackingClockProvider)().toUtc();

  /// Aggiorna il messaggio GPS visibile nella schermata di tracking.
  void _setLocationMessage(String message) {
    ref.read(trackingLocationMessageProvider.notifier).state = message;
  }

  /// Ripulisce il messaggio GPS corrente.
  void _clearLocationMessage() {
    ref.read(trackingLocationMessageProvider.notifier).state = null;
  }

  /// Cancella in modo asincrono la sottoscrizione GPS attiva attendendone il completamento.
  Future<void> _cancelLocationSubscription() async {
    final subscription = _locationSubscription;
    _locationSubscription = null;
    if (subscription != null) {
      await subscription.cancel();
    }
  }

  /// Avvia la cancellazione della sottoscrizione GPS in background senza bloccare lo stop della sessione.
  void _cancelLocationSubscriptionInBackground() {
    final subscription = _locationSubscription;
    _locationSubscription = null;
    if (subscription != null) {
      unawaited(_cancelIgnoringErrors(subscription));
    }
  }

  /// Cancella una `StreamSubscription` ignorando eventuali eccezioni per non lasciare lo stato bloccato.
  Future<void> _cancelIgnoringErrors(
    StreamSubscription<RoutePoint> subscription,
  ) async {
    try {
      await subscription.cancel();
    } catch (_) {
      // Stop must never fail or remain running because stream cancellation failed.
    }
  }

  /// Verifica che latitudine (`[-90, 90]`) e longitudine (`[-180, 180]`) siano numeri finiti validi.
  static bool _isValidCoordinate(double latitude, double longitude) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }
}
