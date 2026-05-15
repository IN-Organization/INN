import 'package:app/app_fonts.dart';
import 'package:flutter/material.dart';

class VendorLanguageController {
  VendorLanguageController._();

  static final ValueNotifier<Locale> locale =
      ValueNotifier<Locale>(const Locale('en'));

  static bool get isArabic => locale.value.languageCode == 'ar';

  static void setLanguageCode(String code) {
    final normalized = code.toLowerCase();
    locale.value = Locale(normalized == 'ar' ? 'ar' : 'en');
  }
}

/// Vendor UI copy only — follows [VendorLanguageController], **not** system RTL.
///
/// Do not use [Directionality]: Arabic phones get RTL layout app-wide; tying strings
/// to RTL would show Arabic in the **user** app (no language toggle there) and in
/// shared widgets like [VendorSlotCalendar]. RTL for vendor chrome comes from
/// [VendorHomeScreen]'s `textDirection` when Arabic is selected.
String vendorText(BuildContext context, String en, String ar) {
  return VendorLanguageController.isArabic ? ar : en;
}

/// Latin UI uses SF Pro; Arabic uses Cairo — matches [VendorHomeScreen] theme.
String vendorSansFont() =>
    AppFonts.sans(isArabic: VendorLanguageController.isArabic);

/// Egyptian pound: Latin vs Arabic abbreviation (e.g. revenue).
String vendorCurrencyCode(BuildContext context) =>
    vendorText(context, 'EGP', 'ج.م.');
