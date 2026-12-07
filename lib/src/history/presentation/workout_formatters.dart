/// Formatta data e ora in formato italiano `dd/MM/yyyy HH:mm` (ora locale).
String formatWorkoutDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  return '${_twoDigits(local.day)}/${_twoDigits(local.month)}/'
      '${_fourDigits(local.year)} ${_twoDigits(local.hour)}:'
      '${_twoDigits(local.minute)}';
}

/// Formatta una durata in modo leggibile scegliendo ore/minuti, minuti/secondi o solo secondi.
String formatWorkoutDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);

  if (hours > 0) {
    return '$hours h ${_twoDigits(minutes)} min';
  }
  if (minutes > 0) {
    return '$minutes min ${_twoDigits(seconds)} s';
  }
  return '$seconds s';
}

/// Formatta una distanza in metri (`m`) sotto 1 km oppure in chilometri (`km`) con virgola decimale.
String formatWorkoutDistance(double meters) {
  if (meters >= 1000) {
    return '${_formatDecimal(meters / 1000)} km';
  }
  return '${meters.round()} m';
}

/// Formatta un intero su almeno due cifre con zero iniziale.
String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Formatta un anno su quattro cifre con zeri iniziali.
String _fourDigits(int value) => value.toString().padLeft(4, '0');

/// Formatta un valore decimale a due cifre sostituendo il punto con la virgola italiana.
String _formatDecimal(double value) {
  return value.toStringAsFixed(2).replaceAll('.', ',');
}
