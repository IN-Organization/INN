import 'package:flutter_test/flutter_test.dart';
import 'package:app/vendor/utils/vendor_bookings_calendar_logic.dart';

void main() {
  group('slotLabelToMinutes / slotDateTimeFromLabel', () {
    final day = DateTime(2026, 6, 3);

    test('parses AM English', () {
      expect(slotLabelToMinutes('9:30 AM'), 9 * 60 + 30);
      final dt = slotDateTimeFromLabel(day, '9:30 AM');
      expect(dt, DateTime(2026, 6, 3, 9, 30));
    });

    test('parses PM English including noon', () {
      expect(slotLabelToMinutes('12:00 PM'), 12 * 60);
      final dt = slotDateTimeFromLabel(day, '12:00 PM');
      expect(dt, DateTime(2026, 6, 3, 12, 0));
    });

    test('parses midnight AM', () {
      expect(slotLabelToMinutes('12:00 AM'), 0);
      final dt = slotDateTimeFromLabel(day, '12:00 AM');
      expect(dt, DateTime(2026, 6, 3, 0, 0));
    });

    test('parses Arabic period labels', () {
      expect(slotLabelToMinutes('3:15 م'), 15 * 60 + 15);
      final dt = slotDateTimeFromLabel(day, '3:15 م');
      expect(dt, DateTime(2026, 6, 3, 15, 15));
    });
  });

  group('bookingScheduleDisplayType', () {
    test('maps schedule types', () {
      expect(
        bookingScheduleDisplayType({'scheduleType': 'external'}),
        'External',
      );
      expect(
        bookingScheduleDisplayType({'schedule_type': 'direct'}),
        'Direct',
      );
      expect(bookingScheduleDisplayType({}), 'IN');
    });
  });
}
