import 'package:app/services/api_client.dart';

/// Pure helpers for vendor partner calendar / time-slot bookings UI.

DateTime? parseVendorBookingDate(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;
  final dt = DateTime.tryParse(value);
  return dt?.toLocal();
}

/// 12-hour slot label, e.g. `3:30 PM` or `3:30 م` when [pmLabel] is Arabic.
String slotLabelFromDate(
  DateTime dt, {
  required String amLabel,
  required String pmLabel,
}) {
  final h24 = dt.hour;
  final hour12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
  final period = h24 < 12 ? amLabel : pmLabel;
  return '$hour12:${dt.minute.toString().padLeft(2, '0')} $period';
}

bool _isPmPeriod(String period) {
  final p = period.trim().toUpperCase();
  return p == 'PM' || p == 'م';
}

bool _isAmPeriod(String period) {
  final p = period.trim().toUpperCase();
  return p == 'AM' || p == 'ص';
}

/// Sort key for slot labels (`9:00 AM`, `9:00 ص`, etc.).
int slotLabelToMinutes(String label) {
  final parts = label.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return 0;
  final hm = parts[0].split(':');
  if (hm.length != 2) return 0;
  final h = int.tryParse(hm[0]) ?? 0;
  final m = int.tryParse(hm[1]) ?? 0;
  final period = parts[1];
  final isPm = _isPmPeriod(period);
  final isAm = _isAmPeriod(period);
  int h24;
  if (isPm) {
    h24 = h == 12 ? 12 : (h % 12) + 12;
  } else if (isAm) {
    h24 = h == 12 ? 0 : (h % 12);
  } else {
    h24 = h % 12;
  }
  return h24 * 60 + m;
}

DateTime? slotDateTimeFromLabel(DateTime day, String label) {
  final parts = label.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return null;
  final hm = parts[0].split(':');
  if (hm.length != 2) return null;
  final h = int.tryParse(hm[0]);
  final m = int.tryParse(hm[1]);
  if (h == null || m == null) return null;
  final period = parts[1];
  final isPm = _isPmPeriod(period);
  final isAm = _isAmPeriod(period);
  late final int hour24;
  if (isPm) {
    hour24 = h == 12 ? 12 : (h % 12) + 12;
  } else if (isAm) {
    hour24 = h == 12 ? 0 : (h % 12);
  } else {
    hour24 = h % 12;
  }
  return DateTime(day.year, day.month, day.day, hour24, m);
}

/// `External`, `IN`, or `Direct` for slot styling.
String bookingScheduleDisplayType(Map<String, dynamic> booking) {
  final raw =
      (booking['scheduleType'] ?? booking['schedule_type'] ?? 'in').toString().toLowerCase();
  if (raw == 'external') return 'External';
  if (raw == 'direct') return 'Direct';
  return 'IN';
}

bool bookingIsCheckedIn(Map<String, dynamic> booking) {
  final v = booking['checkedInAt'] ?? booking['checked_in_at'];
  if (v == null) return false;
  return v.toString().trim().isNotEmpty;
}

String vendorBookingErrorMessage(
  Object error, {
  required String englishFallback,
  required String arabicFallback,
  required bool isArabic,
}) {
  if (error is ApiException) {
    final msg = error.toUserMessage();
    if (msg.isNotEmpty) return msg;
  }
  return isArabic ? arabicFallback : englishFallback;
}
