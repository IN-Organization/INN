import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';

/// Original light palette: white scaffold + blue-grey cards (not green-tinted surfaces).
const Color _lightCard = Color(0xFFEDF2F5);

/// Central [ThemeData] for light and dark mode.
abstract final class AppTheme {
  /// Light: white backgrounds and [_lightCard] for cards — same as pre–Material3 seed defaults.
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: innGreen,
      brightness: Brightness.light,
    ).copyWith(
      // Neutral whites / greys — seed only affects primary (buttons, links), not surfaces.
      surface: Colors.white,
      onSurface: const Color(0xFF1C1B1F),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: _lightCard,
      surfaceContainer: _lightCard,
      surfaceContainerHigh: _lightCard,
      surfaceContainerHighest: _lightCard,
    );

    return _build(
      scheme,
      scaffoldBackground: Colors.white,
      card: _lightCard,
      dialogBg: Colors.white,
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: innGreen,
      brightness: Brightness.dark,
    );

    return _build(
      scheme,
      scaffoldBackground: scheme.surface,
      card: scheme.surfaceContainerHigh,
      dialogBg: scheme.surfaceContainerHigh,
    );
  }

  static ThemeData _build(
    ColorScheme colorScheme, {
    required Color scaffoldBackground,
    required Color card,
    required Color dialogBg,
  }) {
    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      fontFamily: 'Poppins',
      scaffoldBackgroundColor: scaffoldBackground,
      canvasColor: scaffoldBackground,
      cardColor: card,
      dividerColor: colorScheme.outlineVariant,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scaffoldBackground,
        selectedItemColor: innGreen,
        unselectedItemColor: colorScheme.onSurface.withValues(alpha: 0.55),
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
          fontFamily: 'Poppins',
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
          fontFamily: 'Poppins',
        ),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
      ),
      iconTheme: IconThemeData(color: colorScheme.onSurface),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurfaceVariant,
        textColor: colorScheme.onSurface,
      ),
    );
  }
}
