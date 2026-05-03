import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';

/// App shell / page background in light mode (matches IN-Owner `--background`, not pure white).
const Color _lightScaffold = Color(0xFFF8FAFC);

/// Elevated surfaces (cards, grouped content) — cool grey, not green-tinted.
const Color _lightCard = Color(0xFFEDF2F5);

/// Dark shell: page background, bottom nav, and [ColorScheme.surface] baseline.
const Color _darkScaffold = Color(0xFF0B1014);

/// Dark elevated surfaces (cards, dialogs, grouped chips).
const Color _darkCard = Color(0xFF1C1E23);

/// Dark bottom nav: unselected labels + default icon tint.
const Color _darkNavUnselected = Color(0xFF828682);

/// Central [ThemeData] for light and dark mode.
///
/// **Dark mode** (`AppTheme.dark`): uses [ColorScheme.fromSeed] with [innGreen] and
/// [Brightness.dark], with [_darkScaffold] for shell/surface. Other roles:
/// - **Background / scaffold / bottom nav:** [_darkScaffold] (`scheme.surface`)
/// - **Bottom nav unselected:** [_darkNavUnselected]
/// - **Cards & dialogs:** [_darkCard] (`ThemeData.cardColor`, container roles)
/// - **Text / icons on surfaces:** `scheme.onSurface`, `scheme.onSurfaceVariant`
/// - **Dividers:** `scheme.outlineVariant`
///
/// **Light mode:** soft slate canvas ([_lightScaffold]) plus [_lightCard] for cards — avoids
/// harsh `#FFFFFF` full-screen while keeping enough contrast vs dark surfaces.
abstract final class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: innGreen,
      brightness: Brightness.light,
    ).copyWith(
      surface: _lightScaffold,
      onSurface: const Color(0xFF1C1B1F),
      surfaceContainerLowest: _lightScaffold,
      surfaceContainerLow: _lightCard,
      surfaceContainer: _lightCard,
      surfaceContainerHigh: _lightCard,
      surfaceContainerHighest: _lightCard,
    );

    return _build(
      scheme,
      scaffoldBackground: _lightScaffold,
      card: _lightCard,
      dialogBg: _lightCard,
      bottomNavUnselected:
          scheme.onSurface.withOpacity(0.55),
      bottomNavigationBackground: Colors.white,
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: innGreen,
      brightness: Brightness.dark,
    ).copyWith(
      surface: _darkScaffold,
      surfaceContainerLowest: _darkScaffold,
      surfaceContainerLow: _darkCard,
      surfaceContainer: _darkCard,
      surfaceContainerHigh: _darkCard,
      surfaceContainerHighest: _darkCard,
    );

    return _build(
      scheme,
      scaffoldBackground: _darkScaffold,
      card: _darkCard,
      dialogBg: _darkCard,
      bottomNavUnselected: _darkNavUnselected,
      bottomNavigationBackground: null,
    );
  }

  static ThemeData _build(
    ColorScheme colorScheme, {
    required Color scaffoldBackground,
    required Color card,
    required Color dialogBg,
    required Color bottomNavUnselected,
    Color? bottomNavigationBackground,
  }) {
    final bottomNavBg = bottomNavigationBackground ?? scaffoldBackground;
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
        backgroundColor: bottomNavBg,
        selectedItemColor: innGreen,
        unselectedItemColor: bottomNavUnselected,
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
