import 'package:flutter/material.dart';

/// Definizione centralizzata dei temi Material 3 (chiaro e scuro) dell'app.
class AppTheme {
  const AppTheme._();

  // ponytail: ColorScheme.fromSeed replaces 100 lines of hand-maintained Material 3 tokens.
  static const _seedColor = Color(0xFF575992);

  /// Tema chiaro generato dal colore seed principale.
  static ThemeData get light => _theme(
    ColorScheme.fromSeed(seedColor: _seedColor, brightness: Brightness.light),
  );

  /// Tema scuro generato dal colore seed principale.
  static ThemeData get dark => _theme(
    ColorScheme.fromSeed(seedColor: _seedColor, brightness: Brightness.dark),
  );

  /// Costruisce `ThemeData` condiviso applicando forma arrotondata e stili coerenti a card, pulsanti e input.
  static ThemeData _theme(ColorScheme colorScheme) {
    final roundedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarThemeData(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: colorScheme.surfaceTint,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.secondaryContainer,
        surfaceTintColor: colorScheme.surfaceTint,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 1,
        margin: const EdgeInsets.all(8),
        shape: roundedShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          shape: roundedShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          side: BorderSide(color: colorScheme.outline),
          shape: roundedShape,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
