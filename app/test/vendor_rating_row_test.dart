import 'package:flutter_test/flutter_test.dart';
import 'package:app/utils/vendor_rating_row.dart';

void main() {
  group('VendorRatingRow.fromMap', () {
    test('uses username when full name is missing', () {
      final row = VendorRatingRow.fromMap({
        'stars': 5,
        'username': 'sara_ahmed',
        'createdAt': '2026-06-01T12:00:00.000Z',
      });
      expect(row, isNotNull);
      expect(row!.displayName, 'sara_ahmed');
      expect(row.usernameHandle, isNull);
    });

    test('includes activity name from API', () {
      final row = VendorRatingRow.fromMap({
        'fullName': 'Sara Ahmed',
        'stars': 4,
        'activityName': 'Padel Court A',
        'comment': 'Great session',
      });
      expect(row?.activityName, 'Padel Court A');
    });

    test('strips backfill placeholder comment and activity text', () {
      final row = VendorRatingRow.fromMap({
        'fullName': 'Sara Ahmed',
        'stars': 5,
        'comment': 'Backfilled rating',
        'activityName': 'Reservation',
      });
      expect(row?.comment, isEmpty);
      expect(row?.activityName, isNull);
    });

    test('rejects invalid star counts', () {
      expect(VendorRatingRow.fromMap({'stars': 0}), isNull);
      expect(VendorRatingRow.fromMap({'stars': 6}), isNull);
    });
  });

  group('parseVendorRatingsPage', () {
    test('reads total and average from payload', () {
      final page = parseVendorRatingsPage({
        'items': [
          {'fullName': 'Ali', 'stars': 5, 'createdAt': '2026-06-01T12:00:00.000Z'},
        ],
        'total': 12,
        'averageRating': 4.5,
      });
      expect(page.items.length, 1);
      expect(page.total, 12);
      expect(page.averageRating, 4.5);
    });
  });
}
