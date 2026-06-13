/// Pure helpers for vendor Revenue tab (totals + recent transactions).
library;

import 'package:app/vendor/utils/vendor_stats_logic.dart';

enum VendorRevenuePeriod { today, lastWeek, lastMonth, lastYear }

class VendorRevenueTransaction {
  final String title;
  final DateTime? transactionDate;
  final double amountEgp;
  final String guestName;
  final String guestImageUrl;

  const VendorRevenueTransaction({
    required this.title,
    required this.transactionDate,
    required this.amountEgp,
    required this.guestName,
    required this.guestImageUrl,
  });
}

class VendorRevenueSnapshot {
  final List<Map<String, dynamic>> revenueBookings;
  final List<VendorRevenueTransaction> transactions;
  final bool hasUnpaidReservations;
  final bool hasBookingsWithoutListPrice;

  const VendorRevenueSnapshot({
    required this.revenueBookings,
    required this.transactions,
    required this.hasUnpaidReservations,
    required this.hasBookingsWithoutListPrice,
  });
}

String _pickString(
  Map<String, dynamic> booking,
  List<String> keys,
  String fallback,
) {
  for (final key in keys) {
    final value = booking[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return fallback;
}

String _pickStatus(Map<String, dynamic> booking, List<String> keys) {
  return _pickString(booking, keys, '').toLowerCase();
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
  }
  return 0;
}

/// EGP line total for one vendor booking row (0 if missing).
double vendorRevenueBookingAmount(Map<String, dynamic> booking) {
  const keys = [
    'lineAmountEgp',
    'line_amount_egp',
    'linePrice',
    'line_price',
    'paidAmount',
    'paid_amount',
    'amount',
    'price',
    'total',
    'totalAmount',
    'total_amount',
    'offeringPrice',
    'offering_price',
    'hostPaidAmount',
    'host_paid_amount',
  ];
  for (final key in keys) {
    final amount = _asDouble(booking[key]);
    if (amount > 0) return amount;
  }
  return 0;
}

bool vendorRevenueHasPaidSignal(Map<String, dynamic> booking) {
  final paymentStatus = _pickStatus(booking, ['paymentStatus', 'payment_status']);
  if (const {'paid', 'completed', 'success', 'succeeded'}.contains(paymentStatus)) {
    return true;
  }

  final paidAt = booking['directPaymentPaidAt'] ??
      booking['direct_payment_paid_at'] ??
      booking['paidAt'] ??
      booking['paid_at'];
  if (paidAt != null && paidAt.toString().trim().isNotEmpty) return true;

  if (booking['revenueEligible'] == true || booking['revenue_eligible'] == true) {
    return true;
  }

  final status = _pickStatus(booking, ['status', 'bookingStatus', 'booking_status']);
  if (const {'confirmed', 'completed', 'checked_in', 'checked-in'}.contains(status)) {
    return true;
  }

  return false;
}

bool vendorRevenueIsExplicitlyUnpaid(Map<String, dynamic> booking) {
  final paymentStatus = _pickStatus(booking, ['paymentStatus', 'payment_status']);
  if (const {'unpaid', 'pending', 'failed', 'refunded', 'cancelled', 'canceled'}
      .contains(paymentStatus)) {
    return true;
  }

  final paymentMethod =
      _pickStatus(booking, ['paymentMethod', 'payment_method']);
  if (paymentMethod == 'cash') {
    final paidAt = booking['directPaymentPaidAt'] ??
        booking['direct_payment_paid_at'] ??
        booking['paidAt'] ??
        booking['paid_at'];
    if (paidAt == null || paidAt.toString().trim().isEmpty) return true;
  }

  return false;
}

/// Whether this booking should appear in revenue totals and transactions.
bool vendorRevenueCountsForRevenue(Map<String, dynamic> booking) {
  if (vendorStatsIsCancelled(booking) || vendorStatsIsExternal(booking)) {
    return false;
  }
  if (vendorRevenueIsExplicitlyUnpaid(booking)) return false;
  if (!vendorRevenueHasPaidSignal(booking)) return false;
  return vendorRevenueBookingAmount(booking) > 0;
}

/// Confirmed reservation with no price yet (vendor should set offering/activity price).
bool vendorRevenueIsUnpricedReservation(Map<String, dynamic> booking) {
  if (vendorStatsIsCancelled(booking) || vendorStatsIsExternal(booking)) {
    return false;
  }
  if (vendorRevenueIsExplicitlyUnpaid(booking)) return false;
  if (!vendorRevenueHasPaidSignal(booking)) return false;
  return vendorRevenueBookingAmount(booking) <= 0;
}

DateTime vendorRevenueDateOnly(DateTime dt) =>
    DateTime(dt.year, dt.month, dt.day);

DateTime? vendorRevenueBookingSortDate(Map<String, dynamic> booking) {
  final sched = vendorStatsParseDate(
    booking['scheduledStart'] ?? booking['scheduled_start'],
  );
  if (sched != null) return sched;
  final end = vendorStatsParseDate(
    booking['scheduledEnd'] ?? booking['scheduled_end'],
  );
  if (end != null) return end;
  return vendorStatsParseDate(
    booking['bookingCreatedAt'] ??
        booking['booking_created_at'] ??
        booking['createdAt'] ??
        booking['created_at'],
  );
}

bool vendorRevenueIsInPeriod(DateTime dt, VendorRevenuePeriod period) {
  final today = vendorRevenueDateOnly(DateTime.now());
  final scheduled = vendorRevenueDateOnly(dt.toLocal());

  switch (period) {
    case VendorRevenuePeriod.today:
      return scheduled == today;
    case VendorRevenuePeriod.lastWeek:
      final weekStart = today.subtract(const Duration(days: 6));
      return !scheduled.isBefore(weekStart) && !scheduled.isAfter(today);
    case VendorRevenuePeriod.lastMonth:
      final monthStart = today.subtract(const Duration(days: 29));
      return !scheduled.isBefore(monthStart) && !scheduled.isAfter(today);
    case VendorRevenuePeriod.lastYear:
      final yearStart = today.subtract(const Duration(days: 364));
      return !scheduled.isBefore(yearStart) && !scheduled.isAfter(today);
  }
}

double vendorRevenueTotalForPeriod(
  Iterable<Map<String, dynamic>> bookings,
  VendorRevenuePeriod period,
) {
  var sum = 0.0;
  for (final b in bookings) {
    if (!vendorRevenueCountsForRevenue(b)) continue;
    final date = vendorRevenueBookingSortDate(b);
    if (date != null && vendorRevenueIsInPeriod(date, period)) {
      sum += vendorRevenueBookingAmount(b);
    }
  }
  return sum;
}

VendorRevenueSnapshot computeVendorRevenueSnapshot(
  Iterable<dynamic> raw, {
  int transactionLimit = 50,
  String reservationFallbackEn = 'Reservation',
  String reservationFallbackAr = 'حجز',
  String guestFallbackEn = 'Guest',
  String guestFallbackAr = 'ضيف',
  bool isArabic = false,
}) {
  final items = vendorStatsEligibleBookings(raw);

  final sorted = List<Map<String, dynamic>>.from(items)
    ..sort((a, b) {
      final aDate = vendorRevenueBookingSortDate(a);
      final bDate = vendorRevenueBookingSortDate(b);
      return (bDate?.millisecondsSinceEpoch ?? 0)
          .compareTo(aDate?.millisecondsSinceEpoch ?? 0);
    });

  final revenueBookings = <Map<String, dynamic>>[];
  final transactions = <VendorRevenueTransaction>[];
  var hasUnpaid = false;
  var hasUnpriced = false;

  for (final b in sorted) {
    if (vendorRevenueCountsForRevenue(b)) {
      revenueBookings.add(b);
      if (transactions.length < transactionLimit) {
        transactions.add(
          VendorRevenueTransaction(
            title: _pickString(
              b,
              [
                'activityName',
                'activity_name',
                'offeringTitle',
                'offering_title',
                'planTitle',
                'plan_title',
              ],
              isArabic ? reservationFallbackAr : reservationFallbackEn,
            ),
            transactionDate: vendorRevenueBookingSortDate(b),
            amountEgp: vendorRevenueBookingAmount(b),
            guestName: _pickString(
              b,
              [
                'guestName',
                'guest_name',
                'hostName',
                'host_name',
                'userName',
                'user_name',
              ],
              isArabic ? guestFallbackAr : guestFallbackEn,
            ),
            guestImageUrl: _pickString(
              b,
              [
                'guestProfilePhotoUrl',
                'guest_profile_photo_url',
                'hostImageUrl',
                'host_image_url',
                'guestImageUrl',
                'guest_image_url',
                'guestPhotoUrl',
                'profilePhotoUrl',
              ],
              '',
            ),
          ),
        );
      }
    } else if (vendorRevenueIsUnpricedReservation(b)) {
      hasUnpriced = true;
    } else if (vendorRevenueIsExplicitlyUnpaid(b) &&
        !vendorStatsIsCancelled(b) &&
        !vendorStatsIsExternal(b)) {
      hasUnpaid = true;
    }
  }

  return VendorRevenueSnapshot(
    revenueBookings: revenueBookings,
    transactions: transactions,
    hasUnpaidReservations: hasUnpaid,
    hasBookingsWithoutListPrice: hasUnpriced,
  );
}
