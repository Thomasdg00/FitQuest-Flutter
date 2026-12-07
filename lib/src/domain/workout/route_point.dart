// ponytail: unified live + persisted route point into one model with optional DB ids.
/// Singolo punto GPS di un percorso, usato sia in tracking live sia nei record salvati su DB.
class RoutePoint {
  const RoutePoint({
    this.id,
    this.workoutId,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
  });

  final int? id;
  final int? workoutId;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
}
