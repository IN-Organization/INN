import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/app_fonts.dart';

/// Light page background and elevated surfaces ([innLightBackground], [innLightCard]).
const Color _lightScaffold = innLightBackground;
const Color _lightCard = innLightCard;

/// Dark shell: page background, bottom nav, and [ColorScheme.surface] baseline.
const Color _darkScaffold = innDarkBackground;

/// Dark elevated surfaces (cards, dialogs, search fields, grouped chips).
const Color _darkCard = innDarkSurface;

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
/// **Light mode:** white canvas ([_lightScaffold]) plus [_lightCard] for cards and dialogs.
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
      onSurface: const Color(0xFFE8EAED),
      onSurfaceVariant: const Color(0xFF9AA0A6),
      outline: innDarkDivider(0.5),
      outlineVariant: innDarkDivider(0.5),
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
      divider: innDarkDivider(0.5),
      bottomNavUnselected: _darkNavUnselected,
      bottomNavigationBackground: _darkScaffold,
    );
  }

  static ThemeData _build(
    ColorScheme colorScheme, {
    required Color scaffoldBackground,
    required Color card,
    required Color dialogBg,
    required Color bottomNavUnselected,
    Color? divider,
    Color? bottomNavigationBackground,
  }) {
    final bottomNavBg = bottomNavigationBackground ?? scaffoldBackground;
    final latinFont = AppFonts.latinSans();
    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      fontFamily: latinFont,
      scaffoldBackgroundColor: scaffoldBackground,
      canvasColor: scaffoldBackground,
      cardColor: card,
      dividerColor: divider ?? colorScheme.outlineVariant,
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
          fontFamily: latinFont,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: bottomNavBg,
        selectedItemColor: innGreen,
        unselectedItemColor: bottomNavUnselected,
        selectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
          fontFamily: latinFont,
        ),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
          fontFamily: latinFont,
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
