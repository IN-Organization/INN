/// Pure helpers for vendor partner Stats tab (bookings KPIs + 7-day chart).
library;

const int vendorStatsRecentRatingsLimit = 15;

bool vendorStatsIsCancelled(Map<String, dynamic> booking) {
  final status = (booking['bookingStatus'] ?? booking['booking_status'] ?? '')
      .toString()
      .toLowerCase();
  return status == 'cancelled' || status == 'canceled';
}

bool vendorStatsIsExternal(Map<String, dynamic> booking) {
  final type =
      (booking['scheduleType'] ?? booking['schedule_type'] ?? '').toString().toLowerCase();
  return type == 'external';
}

/// ISO strings, SQL-style timestamps, epoch ms/sec, or Firestore-style maps.
DateTime? vendorStatsParseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value.toLocal();
  if (value is int) {
    if (value > 9999999999) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true).toLocal();
    }
    return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true).toLocal();
  }
  if (value is double) {
    final i = value.round();
    if (i > 9999999999) {
      return DateTime.fromMillisecondsSinceEpoch(i, isUtc: true).toLocal();
    }
    return DateTime.fromMillisecondsSinceEpoch(i * 1000, isUtc: true).toLocal();
  }
  if (value is String) {
    final s = value.trim();
    if (s.isEmpty) return null;
    var dt = DateTime.tryParse(s);
    if (dt != null) return dt.toLocal();
    final normalized = s.contains('T') ? s : s.replaceFirst(RegExp(r'\s+'), 'T');
    dt = DateTime.tryParse(normalized);
    if (dt != null) return dt.toLocal();
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) {
      dt = DateTime.tryParse('${s}T00:00:00');
      if (dt != null) return dt.toLocal();
    }
    return null;
  }
  if (value is Map) {
    final sec = value['_seconds'] ?? value['seconds'];
    if (sec is int) {
      final nanos = value['_nanoseconds'] ?? value['nanoseconds'];
      final extraMs = nanos is int ? (nanos / 1000000).round() : 0;
      return DateTime.fromMillisecondsSinceEpoch(sec * 1000 + extraMs, isUtc: true)
          .toLocal();
    }
  }
  return null;
}

DateTime? vendorStatsScheduledStart(Map<String, dynamic> booking) {
  return vendorStatsParseDate(
    booking['scheduledStart'] ?? booking['scheduled_start'],
  );
}

bool vendorStatsIsSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

List<Map<String, dynamic>> vendorStatsEligibleBookings(
  Iterable<dynamic> raw,
) {
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((b) => !vendorStatsIsCancelled(b) && !vendorStatsIsExternal(b))
      .toList(growable: false);
}

class VendorStatsSnapshot {
  final int todayBookings;
  final int checkedInToday;
  final int totalReservations;
  final List<({String label, int value})> last7DaysSeries;

  const VendorStatsSnapshot({
    required this.todayBookings,
    required this.checkedInToday,
    required this.totalReservations,
    required this.last7DaysSeries,
  });
}

VendorStatsSnapshot computeVendorStatsSnapshot(
  List<Map<String, dynamic>> bookings, {
  DateTime? now,
}) {
  final anchor = now ?? DateTime.now();
  final today = DateTime(anchor.year, anchor.month, anchor.day);

  var todayCount = 0;
  var checkedInToday = 0;

  for (final b in bookings) {
    final scheduled = vendorStatsScheduledStart(b);
    if (scheduled != null && vendorStatsIsSameCalendarDay(scheduled, today)) {
      todayCount++;
      final checkedIn = b['checkedInAt'] ?? b['checked_in_at'];
      if (checkedIn != null && checkedIn.toString().trim().isNotEmpty) {
        checkedInToday++;
      }
    }
  }

  final days = List.generate(
    7,
    (i) => DateTime(today.year, today.month, today.day - (6 - i)),
  );

  final series = <({String label, int value})>[];
  for (final d in days) {
    var count = 0;
    for (final b in bookings) {
      final scheduled = vendorStatsScheduledStart(b);
      if (scheduled != null && vendorStatsIsSameCalendarDay(scheduled, d)) {
        count++;
      }
    }
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    series.add((label: '$dd/$mm', value: count));
  }

  return VendorStatsSnapshot(
    todayBookings: todayCount,
    checkedInToday: checkedInToday,
    totalReservations: bookings.length,
    last7DaysSeries: series,
  );
}
