import 'package:flutter/foundation.dart';

/// App typography: SF Pro for English/Latin, Cairo for Arabic (vendor locale).
abstract final class AppFonts {
  static const String arabic = 'Cairo';

  /// Bundled family for Android / web / desktop (see [pubspec.yaml]).
  static const String latinBundled = 'SF Pro Text';

  /// Apple system SF Pro Text proxy (iOS / macOS).
  static const String latinApple = 'CupertinoSystemText';

  /// Latin/English UI — SF Pro on all platforms.
  static String latinSans() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return latinApple;
      default:
        return latinBundled;
    }
  }

  /// Vendor/shared widgets: Cairo when Arabic is selected, otherwise SF Pro.
  static String sans({required bool isArabic}) =>
      isArabic ? arabic : latinSans();
}
