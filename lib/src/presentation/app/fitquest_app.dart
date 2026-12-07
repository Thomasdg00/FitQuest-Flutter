import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../core/theme/app_theme.dart';
import '../../history/presentation/history_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../tracking/presentation/tracking_screen.dart';

/// Widget radice dell'applicazione FitQuest.
class FitQuestApp extends StatelessWidget {
  const FitQuestApp({super.key});

  /// Configura `MaterialApp` con tema Material 3, localizzazione italiana e shell principale.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FitQuest Flutter',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const FitQuestShell(),
    );
  }
}

/// Contenitore principale con barra di navigazione inferiore a tre sezioni.
class FitQuestShell extends StatefulWidget {
  const FitQuestShell({super.key});

  /// Crea lo stato della shell di navigazione.
  @override
  State<FitQuestShell> createState() => _FitQuestShellState();
}

/// Stato della shell che mantiene l'indice della tab selezionata.
class _FitQuestShellState extends State<FitQuestShell> {
  var _selectedIndex = 0;

  /// Costruisce lo `Scaffold` con la schermata attiva e la `NavigationBar`.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screenFor(_selectedIndex),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectDestination,
        destinations: const [
          NavigationDestination(
            key: Key('nav-home'),
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            key: Key('nav-tracking'),
            icon: Icon(Icons.directions_run),
            label: 'Attività',
          ),
          NavigationDestination(
            key: Key('nav-history'),
            icon: Icon(Icons.history),
            label: 'Cronologia',
          ),
        ],
      ),
    );
  }

  /// Aggiorna la sezione attiva nella barra di navigazione.
  void _selectDestination(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  /// Restituisce la schermata corrispondente all'indice selezionato (Home, Attività, Cronologia).
  Widget _screenFor(int index) {
    return switch (index) {
      0 => HomeScreen(onStartTracking: () => _selectDestination(1)),
      1 => const TrackingScreen(),
      _ => const HistoryScreen(),
    };
  }
}
