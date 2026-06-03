import 'package:flutter_test/flutter_test.dart';
import 'package:app/user/utils/plan_vendor_slots.dart';

void main() {
  group('vendorAcceptsPlanSlotPick', () {
    test('true only when isReservable is explicitly true', () {
      expect(vendorAcceptsPlanSlotPick({'isReservable': true}), isTrue);
      expect(vendorAcceptsPlanSlotPick({'is_reservable': true}), isTrue);
    });

    test('false when closed, null, or only operating hours open', () {
      expect(vendorAcceptsPlanSlotPick({'isReservable': false}), isFalse);
      expect(vendorAcceptsPlanSlotPick({}), isFalse);
      expect(
        vendorAcceptsPlanSlotPick({
          'operatingHours': {
            'monday': {'isOpen': true},
          },
        }),
        isFalse,
      );
    });
  });
}
