import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/presentation/app/fitquest_app.dart';

export 'src/presentation/app/fitquest_app.dart';

/// Punto di ingresso dell'applicazione.
/// Avvia `FitQuestApp` avvolto in un `ProviderScope` di Riverpod per la gestione dello stato.
void main() {
  runApp(const ProviderScope(child: FitQuestApp()));
}
