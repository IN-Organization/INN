import 'package:flutter/material.dart';

/// Shared ticket screen + pass styling (hosted plan + activity booking).
class TicketPassStyle {
  TicketPassStyle._();

  /// Page behind the white notched pass (light).
  static const Color screenBgLight = Color(0xFFFFFFFF);
  static const Color screenBgDark = Color(0xFF121518);

  static const Color paperLight = Color(0xFFFFFFFF);
  static const Color paperDark = Color(0xFF1E2226);

  static const Color inkLight = Color(0xFF141414);
  static const Color inkDark = Color(0xFFE8EAED);

  static const Color mutedLight = Color(0xFF666666);
  static const Color mutedDark = Color(0xFF9AA0A6);

  static const Color dividerLight = Color(0xFFE6E6E6);
  static const Color dividerDark = Color(0xFF343A40);

  static const double contentPaddingTop = 24;
  static const double contentPaddingBottom = 24;
  static const double qrSize = 176;
  static const double brandingLogoHeight = 34;
  static const String brandingLogoAsset = 'assets/logo=black.svg';

  static double bodyTopPadding(double topInset) => topInset + kToolbarHeight + 8;

  static Color screenBackground(bool isDark) =>
      isDark ? screenBgDark : screenBgLight;

  static Color paper(bool isDark) => isDark ? paperDark : paperLight;

  static Color ink(bool isDark) => isDark ? inkDark : inkLight;

  static Color muted(bool isDark) => isDark ? mutedDark : mutedLight;

  static Color divider(bool isDark) => isDark ? dividerDark : dividerLight;

  static List<BoxShadow> passShadow(bool isDark) => [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.08),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];
}
