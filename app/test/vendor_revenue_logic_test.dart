import 'package:flutter_test/flutter_test.dart';
import 'package:app/vendor/utils/vendor_revenue_logic.dart';

void main() {
  group('vendorRevenueBookingAmount', () {
    test('reads lineAmountEgp and line_price', () {
      expect(
        vendorRevenueBookingAmount({'lineAmountEgp': 250}),
        250,
      );
      expect(
        vendorRevenueBookingAmount({'line_price': 100}),
        100,
      );
    });
  });

  group('vendorRevenueCountsForRevenue', () {
    test('counts paid direct booking with line price', () {
      final b = {
        'scheduleType': 'direct',
        'paymentStatus': 'paid',
        'lineAmountEgp': 300,
        'scheduledStart': '2026-06-01T10:00:00.000Z',
      };
      expect(vendorRevenueCountsForRevenue(b), isTrue);
    });

    test('excludes external and cancelled', () {
      expect(
        vendorRevenueCountsForRevenue({
          'scheduleType': 'external',
          'lineAmountEgp': 100,
          'paymentStatus': 'paid',
        }),
        isFalse,
      );
      expect(
        vendorRevenueCountsForRevenue({
          'bookingStatus': 'cancelled',
          'lineAmountEgp': 100,
          'paymentStatus': 'paid',
        }),
        isFalse,
      );
    });

    test('excludes unpaid cash without paidAt', () {
      expect(
        vendorRevenueCountsForRevenue({
          'paymentMethod': 'cash',
          'lineAmountEgp': 200,
          'status': 'confirmed',
        }),
        isFalse,
      );
    });

    test('includes cash when direct_payment_paid_at is set', () {
      expect(
        vendorRevenueCountsForRevenue({
          'paymentMethod': 'cash',
          'lineAmountEgp': 200,
          'direct_payment_paid_at': '2026-06-01T12:00:00Z',
        }),
        isTrue,
      );
    });
  });

  group('computeVendorRevenueSnapshot', () {
    test('builds transactions and period total', () {
      final snap = computeVendorRevenueSnapshot([
        {
          'paymentStatus': 'paid',
          'lineAmountEgp': 100,
          'scheduledStart': DateTime.now().toUtc().toIso8601String(),
          'guestName': 'Sara',
          'activityName': 'Padel',
        },
        {
          'paymentStatus': 'pending',
          'lineAmountEgp': 50,
          'scheduledStart': DateTime.now().toUtc().toIso8601String(),
        },
      ]);

      expect(snap.transactions, hasLength(1));
      expect(snap.transactions.first.amountEgp, 100);
      expect(snap.transactions.first.guestName, 'Sara');
      expect(snap.hasUnpaidReservations, isTrue);

      final total = vendorRevenueTotalForPeriod(
        snap.revenueBookings,
        VendorRevenuePeriod.today,
      );
      expect(total, 100);
    });
  });
}
