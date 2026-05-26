import 'package:flutter/material.dart';

/// IN brand color from design (#02c0a7)
const Color innGreen = Color(0xFF02c0a7);

/// Vendor calendar “checked in / success” (distinct from brand teal).
const Color innCheckInSuccessGreen = Color(0xFF00BF63);

/// Light theme page background.
const Color innLightBackground = Color(0xFFFFFFFF);

/// Light theme cards and grouped panels.
const Color innLightCard = Color(0xFFF8F9FB);

/// Dark theme page background.
const Color innDarkBackground = Color(0xFF000000);

/// Dark theme cards, search fields, and grouped panels.
const Color innDarkSurface = Color(0xFF131313);

/// Dark theme dividers and hairlines (#6E6E6E @ 50% by default).
const Color innDarkDividerBase = Color(0xFF6E6E6E);

Color innDarkDivider([double opacity = 0.5]) =>
    innDarkDividerBase.withOpacity(opacity);

/// Muted divider — light: #E0E0E0 @ 30%; dark: #6E6E6E @ 50%.
Color innMutedDividerColor(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return isDark
      ? innDarkDivider(0.5)
      : const Color(0xFFE0E0E0).withOpacity(0.3);
}
