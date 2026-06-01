/// Check-in / ticket code branding for the IN app.
abstract final class CheckInBranding {
  /// Manual code on tickets, e.g. `IN-A1B2C3D4E5` (stored in DB).
  static const manualPrefix = 'IN-';

  /// QR payloads for direct activity tickets.
  static const qrDirectPrefix = 'IN_DIRECT:';
  static const qrDirectBookingPrefix = 'IN_DIRECT_BOOKING:';

  /// Plan QR deep-link scheme.
  static const qrCheckInSchemePrefix = 'in:checkin:';

  static String qrDirect(String confirmationCode) =>
      '$qrDirectPrefix$confirmationCode';

  static String qrDirectBooking(String bookingId) =>
      '$qrDirectBookingPrefix$bookingId';

  static String qrCheckInScheme(String checkInCode) =>
      '$qrCheckInSchemePrefix$checkInCode';

  /// Legacy DB rows may still store `INN-`; show as `IN-` on the pass.
  static String normalizeManualCodeBody(String code) {
    var c = code.trim().replaceFirst(RegExp(r'^#+'), '');
    if (c.isEmpty) return c;
    final upper = c.toUpperCase();
    if (upper.startsWith('INN-')) {
      c = '$manualPrefix${c.substring(4)}';
    }
    return c;
  }

  /// Display form with leading `#`.
  static String displayManualCode(String code) {
    final c = normalizeManualCodeBody(code);
    if (c.isEmpty) return '···';
    return '#$c';
  }

  /// Fallback label when API did not return `confirmation_code` yet.
  static String displayManualCodeFromBookingId(String bookingId) {
    final hex = bookingId.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (hex.isEmpty) return '···';
    final body =
        hex.length >= 10 ? hex.substring(0, 10) : hex.padRight(10, '0');
    return '#$manualPrefix${body.toUpperCase()}';
  }

  /// Normalizes QR text or manual entry to a check-in code (e.g. `IN-A1B2C3D4E5`).
  static String? normalizeScanInput(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    if (s.isEmpty) return null;
    final lower = s.toLowerCase();
    const schemes = [qrCheckInSchemePrefix, 'inn:checkin:'];
    for (final prefix in schemes) {
      if (lower.startsWith(prefix)) {
        s = s.substring(prefix.length).trim();
        break;
      }
    }
    s = s.replaceAll(RegExp(r'\s+'), '');
    s = s.replaceFirst(RegExp(r'^#+'), '');
    if (s.isEmpty) return null;
    return s.toUpperCase();
  }
}
