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

String vendorText(BuildContext context, String en, String ar) {
  final dir = Directionality.maybeOf(context);
  final isArabic =
      dir == TextDirection.rtl || VendorLanguageController.isArabic;
  return isArabic ? ar : en;
}

/// Latin UI uses Poppins; Arabic uses Cairo — matches [VendorHomeScreen] theme.
String vendorSansFont() =>
    VendorLanguageController.isArabic ? 'Cairo' : 'Poppins';

/// Egyptian pound: Latin vs Arabic abbreviation (e.g. revenue).
String vendorCurrencyCode(BuildContext context) =>
    vendorText(context, 'EGP', 'ج.م.');
