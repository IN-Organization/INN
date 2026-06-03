import 'package:flutter_test/flutter_test.dart';
import 'package:app/vendor/utils/vendor_stats_logic.dart';

void main() {
  group('vendorStatsEligibleBookings', () {
    test('excludes cancelled and external rows', () {
      final raw = [
        {'bookingStatus': 'confirmed', 'scheduleType': 'in'},
        {'booking_status': 'cancelled'},
        {'schedule_type': 'external'},
      ];
      expect(vendorStatsEligibleBookings(raw).length, 1);
    });
  });

  group('computeVendorStatsSnapshot', () {
    final anchor = DateTime(2026, 6, 2, 15);

    test('counts today bookings and check-ins', () {
      final bookings = [
        {
          'scheduledStart': '2026-06-02T10:00:00.000Z',
          'checkedInAt': '2026-06-02T11:00:00.000Z',
        },
        {
          'scheduled_start': '2026-06-02T14:00:00.000Z',
        },
        {
          'scheduledStart': '2026-06-01T10:00:00.000Z',
          'checkedInAt': '2026-06-01T11:00:00.000Z',
        },
      ];
      final snap = computeVendorStatsSnapshot(bookings, now: anchor);
      expect(snap.todayBookings, 2);
      expect(snap.checkedInToday, 1);
      expect(snap.totalReservations, 3);
      expect(snap.last7DaysSeries.length, 7);
      expect(snap.last7DaysSeries.last.value, 2);
    });

    test('handles missing schedule without crashing', () {
      final snap = computeVendorStatsSnapshot([
        {'bookingStatus': 'confirmed'},
      ], now: anchor);
      expect(snap.todayBookings, 0);
      expect(snap.totalReservations, 1);
    });
  });
}
